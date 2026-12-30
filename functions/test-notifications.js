const assert = require('assert')
const admin = require('firebase-admin')
const constants = require('./constants.json')
const notifications = require('./notifications.js')
const authentication = require('./authentication.js')

const createMockRes = () => {
  let resolveDone
  const done = new Promise(resolve => {
    resolveDone = resolve
  })
  const res = {
    statusCode: null,
    body: null,
    headers: {},
    done,
    setHeader(k, v) {
      this.headers[k] = v
    },
    getHeader(k) {
      return this.headers[k]
    },
    status(code) {
      this.statusCode = code
      return this
    },
    json(payload) {
      this.body = payload
      resolveDone(this)
      return this
    },
    end() {
      resolveDone(this)
      return this
    },
  }
  return res
}

const runTests = async () => {
  let passed = 0
  const test = async (name, fn) => {
    await fn()
    passed += 1
    console.log(`PASS: ${name}`)
  }

  await test('all SCHOOL_CONDITIONALS are valid FCM expressions without negation and <= 5 topics', async () => {
    assert.strictEqual(constants.SCHOOL_CONDITIONALS.length, constants.SCHOOL_NAMES.length)
    constants.SCHOOL_CONDITIONALS.forEach((condition, idx) => {
      assert.strictEqual(
        condition.includes('!'),
        false,
        `Condition ${idx} must not use negation (!): ${condition}`
      )
      const topicMatches = condition.match(/'[a-zA-Z0-9-_.~%]+' in topics/g) || []
      assert.ok(topicMatches.length >= 1 && topicMatches.length <= 5, `Condition ${idx} topic count out of bounds: ${condition}`)
    })
  })

  await test('parseAdminNotificationRequest accepts numeric 0..4 and string "0".."4"', async () => {
    for (let i = 0; i < constants.SCHOOL_NAMES.length; i += 1) {
      const fromNumber = notifications.parseAdminNotificationRequest({
        schoolInt: i,
        message: '  Hello families!  ',
        title: '',
      })
      assert.strictEqual(fromNumber.error, undefined)
      assert.strictEqual(fromNumber.notification.notification.title, constants.SCHOOL_NAMES[i])
      assert.strictEqual(fromNumber.notification.notification.body, 'Hello families!')
      assert.strictEqual(fromNumber.notification.condition, constants.SCHOOL_CONDITIONALS[i])
      assert.strictEqual(fromNumber.notification.android.priority, 'high')
      assert.strictEqual(fromNumber.dryRun, false)

      const fromString = notifications.parseAdminNotificationRequest({
        schoolInt: String(i),
        message: 'Test',
        title: '  Custom Title  ',
        dryRun: true,
      })
      assert.strictEqual(fromString.error, undefined)
      assert.strictEqual(fromString.notification.notification.title, 'Custom Title')
      assert.strictEqual(fromString.dryRun, true)
    }
  })

  await test('parseAdminNotificationRequest rejects invalid inputs', async () => {
    const invalidBodies = [
      null,
      {},
      { schoolInt: 4, message: '' },
      { schoolInt: 4, message: '   ' },
      { schoolInt: -1, message: 'Hi' },
      { schoolInt: 5, message: 'Hi' },
      { schoolInt: '', message: 'Hi' },
      { schoolInt: null, message: 'Hi' },
      { schoolInt: 'abc', message: 'Hi' },
      { schoolInt: 1.5, message: 'Hi' },
    ]
    invalidBodies.forEach(body => {
      const result = notifications.parseAdminNotificationRequest(body)
      assert.ok(result.error, `Expected error for body: ${JSON.stringify(body)}`)
    })
  })

  // Stub auth & messaging for handler tests
  const originalAuth = authentication.authenticateRequest
  const stubAdminMethod = (name, fn) => {
    const descriptor = Object.getOwnPropertyDescriptor(admin, name)
    Object.defineProperty(admin, name, {
      configurable: true,
      writable: true,
      value: fn,
    })
    return () => {
      if (descriptor) {
        Object.defineProperty(admin, name, descriptor)
      } else {
        delete admin[name]
      }
    }
  }

  let restoreMessaging = () => {}
  try {
    await test('sendFromAdmin returns 403 when unauthenticated', async () => {
      authentication.authenticateRequest = async () => 'No user found - no auth token present'
      const req = { method: 'POST', headers: {}, body: { schoolInt: 4, message: 'Test' } }
      const res = createMockRes()
      notifications.sendFromAdmin(req, res)
      await res.done
      assert.strictEqual(res.statusCode, 403)
      assert.strictEqual(res.body.message, 'No user found - no auth token present')
    })

    await test('sendFromAdmin returns 400 when schoolInt is invalid', async () => {
      authentication.authenticateRequest = async () => null
      const req = { method: 'POST', headers: {}, body: { schoolInt: 99, message: 'Test' } }
      const res = createMockRes()
      notifications.sendFromAdmin(req, res)
      await res.done
      assert.strictEqual(res.statusCode, 400)
    })

    await test('sendFromAdmin sends to all 5 school targets (0..4) with dryRun support', async () => {
      authentication.authenticateRequest = async () => null
      const sentCalls = []
      restoreMessaging = stubAdminMethod('messaging', () => ({
        send: async (msg, dryRun) => {
          sentCalls.push({ msg, dryRun })
          return 'projects/csbcprod/messages/mock-id'
        },
      }))

      const responses = await Promise.all(
        [0, 1, 2, 3, 4].map(schoolInt => {
          const req = {
            method: 'POST',
            headers: {},
            body: { schoolInt, title: 'Alert Test', message: 'School update', dryRun: true },
          }
          const res = createMockRes()
          notifications.sendFromAdmin(req, res)
          return res.done
        })
      )

      responses.forEach(res => {
        assert.strictEqual(res.statusCode, 200)
        assert.strictEqual(res.body.dryRun, true)
      })
      assert.strictEqual(sentCalls.length, 5)
      constants.SCHOOL_CONDITIONALS.forEach((cond, idx) => {
        assert.strictEqual(sentCalls[idx].msg.condition, cond)
        assert.strictEqual(sentCalls[idx].dryRun, true)
      })
      restoreMessaging()
    })

    await test('sendFromAdmin returns 500 with error message when FCM rejects', async () => {
      authentication.authenticateRequest = async () => null
      restoreMessaging = stubAdminMethod('messaging', () => ({
        send: async () => {
          throw new Error('FCM failure')
        },
      }))
      const req = { method: 'POST', headers: {}, body: { schoolInt: 4, message: 'Test' } }
      const res = createMockRes()
      notifications.sendFromAdmin(req, res)
      await res.done
      assert.strictEqual(res.statusCode, 500)
      assert.ok(res.body.message.includes('FCM failure'))
      restoreMessaging()
    })
  } finally {
    authentication.authenticateRequest = originalAuth
    restoreMessaging()
  }

  // Test authentication.authenticateRequest permission handling (including numeric 0!)
  let restoreAdminAuth = () => {}
  let restoreAdminDatabase = () => {}
  try {
    await test('authenticateRequest accepts numeric notificationSchool 0 and empty additionalPermissions', async () => {
      restoreAdminAuth = stubAdminMethod('auth', () => ({
        verifyIdToken: async () => ({ email: 'admin@csbcsaints.org', email_verified: true }),
      }))
      restoreAdminDatabase = stubAdminMethod('database', () => ({
        ref: () => ({
          once: async () => ({
            val: () => ({
              u1: { email: 'admin@csbcsaints.org', notificationSchool: 0 },
            }),
          }),
        }),
      }))

      const resWithPerm = await authentication.authenticateRequest(
        { authorization: 'Bearer valid-token' },
        ['notificationSchool']
      )
      assert.strictEqual(resWithPerm, null)

      const resNoExtraPerms = await authentication.authenticateRequest(
        { authorization: 'Bearer valid-token' },
        []
      )
      assert.strictEqual(resNoExtraPerms, null)
      restoreAdminAuth()
      restoreAdminDatabase()
    })

    await test('authenticateRequest rejects users without notificationSchool permission', async () => {
      restoreAdminAuth = stubAdminMethod('auth', () => ({
        verifyIdToken: async () => ({ email: 'teacher@csbcsaints.org', email_verified: true }),
      }))
      restoreAdminDatabase = stubAdminMethod('database', () => ({
        ref: () => ({
          once: async () => ({
            val: () => ({
              u2: { email: 'teacher@csbcsaints.org', notificationSchool: false },
            }),
          }),
        }),
      }))

      const resDenied = await authentication.authenticateRequest(
        { authorization: 'Bearer valid-token' },
        ['notificationSchool']
      )
      assert.ok(resDenied && resDenied.includes('does not have the appropriate permissions'))
      restoreAdminAuth()
      restoreAdminDatabase()
    })
  } finally {
    restoreAdminAuth()
    restoreAdminDatabase()
  }

  console.log(`\nAll ${passed} tests passed!`)
}

runTests().catch(err => {
  console.error('Test failed:', err)
  process.exit(1)
})
