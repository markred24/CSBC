if (process.env.FUNCTIONS_EMULATOR) {
  process.env.GOOGLE_APPLICATION_CREDENTIALS = './csbcprod-firebase-adminsdk-hyxgt-2cfbbece24.json'
}
const constants = require('./constants.json')
const admin = require('firebase-admin')
const cors = require('cors')({ origin: true })
const authentication = require('./authentication')

const createNotificationObject = (title, body, condition) => {
  return {
    //Both HS and ES
    notification: {
      title: title,
      body: body,
    },
    android: {
      priority: 'high',
      ttl: 86400000,
      notification: { sound: 'default' },
    },
    apns: {
      payload: {
        aps: {
          sound: 'default',
        },
      },
    },
    condition: condition,
  }
}

exports.createNotificationObject = createNotificationObject

const parseAdminNotificationRequest = body => {
  if (!body || typeof body !== 'object') {
    return { error: 'Invalid parameters' }
  }

  const { message, schoolInt, title, dryRun } = body
  const parsedSchoolInt =
    schoolInt === undefined || schoolInt === null || schoolInt === ''
      ? NaN
      : Number(schoolInt)

  if (
    !Number.isInteger(parsedSchoolInt) ||
    parsedSchoolInt < 0 ||
    parsedSchoolInt >= constants.SCHOOL_NAMES.length
  ) {
    return { error: 'Invalid school selection' }
  }

  if (typeof message !== 'string' || message.trim().length === 0) {
    return { error: 'Notification message is required' }
  }

  const trimmedTitle = typeof title === 'string' ? title.trim() : ''
  const resolvedTitle = trimmedTitle || constants.SCHOOL_NAMES[parsedSchoolInt]

  return {
    notification: createNotificationObject(
      resolvedTitle,
      message.trim(),
      constants.SCHOOL_CONDITIONALS[parsedSchoolInt]
    ),
    dryRun: dryRun === true,
  }
}

exports.parseAdminNotificationRequest = parseAdminNotificationRequest

exports.sendFromAdmin = async (req, res) => {
  cors(req, res, async () => {
    const unauthenticated = await authentication.authenticateRequest(req.headers, ['notificationSchool'])
    if (unauthenticated) return res.status(403).json({ message: unauthenticated })

    const parsed = parseAdminNotificationRequest(req.body)
    if (parsed.error) {
      return res.status(400).json({ message: parsed.error })
    }

    const alertNotif = parsed.notification
    console.log('Sending alert message with body of:')
    console.log(alertNotif)

    return admin
      .messaging()
      .send(alertNotif, parsed.dryRun)
      .then(response => {
        console.log('Successfully sent alert message: ', JSON.stringify(response))
        return res.status(200).json({
          message: 'Successfully sent alert message: ' + JSON.stringify(response),
          dryRun: parsed.dryRun,
        })
      })
      .catch(error => {
        console.log('Error sending message: ', error)
        const errMessage = error && error.message ? error.message : String(error)
        return res.status(500).json({ message: 'Error sending message: ' + errMessage })
      })
  })
}

exports.sendNotification = async notificationObject => {
  try {
    let response = await admin.messaging().send(notificationObject)
    console.log('success')
    return 'Successfully sent notification ' + JSON.stringify(response)
  } catch (error) {
    console.log(error)
    return 'Error sending message: ' + error
  }
}
