if (process.env.FUNCTIONS_EMULATOR) {
  process.env.GOOGLE_APPLICATION_CREDENTIALS = './csbcprod-firebase-adminsdk-hyxgt-2cfbbece24.json'
}
const admin = require('firebase-admin')
const constants = require('./constants.json')
const notifications = require('./notifications.js')
const firebase = require('./firebase')

// Morning maintenance job: resets Seton schedule, pushes any new banner alerts, and refreshes lunch links.
// Daily school-day notifications are scheduled locally on each user's device at their chosen time.
exports.createAndSend = async () => {
  /* Reset schedule to default */
  await firebase.writeToRef('Schools/seton/scheduleInUse', 1)

  await createAndSendAlertNotification()

  await require('./lunch.js').getLinks()
}

/* Send Alert as Notification if present */
async function createAndSendAlertNotification() {
  let bannerAlert = await firebase.getDataFromRef('BannerAlert')
  const { message, previousMessages, autoNotify } = bannerAlert

  console.log('Banner message: ' + message)

  if (!message || message === '' || message === 'nil' || message === 'null') {
    console.log('Not sending alert notification because no banner message was found.')
    return
  }
  if (!autoNotify) {
    console.log('Not sending alert notification because autoNotify is off.')
    return
  }
  if (previousMessages && Object.values(previousMessages).includes(message)) {
    console.log('Not sending alert notification because this message has already been sent')
    return
  }

  let alertNotif = notifications.createNotificationObject(
    'Alert',
    message,
    constants.SCHOOL_CONDITIONALS[4]
  )
  try {
    let response = await admin.messaging().send(alertNotif)
    console.log('Successfully sent alert message:')
    console.log(response)
    await admin.database().ref('BannerAlert/previousMessages').push(message)
  } catch (err) {
    console.log('Error sending message:')
    console.log(err)
  }
}
