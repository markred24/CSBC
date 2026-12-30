if (process.env.FUNCTIONS_EMULATOR) {
  process.env.GOOGLE_APPLICATION_CREDENTIALS = './csbcprod-firebase-adminsdk-hyxgt-2cfbbece24.json'
}
const admin = require('firebase-admin')
const notifications = require('./notifications.js')
const firebase = require('./firebase')
const schoolCalendar = require('./school-calendar.js')

// Sends morning notifications every school day
exports.createAndSend = async () => {
  /* Reset schedule to default */
  await firebase.writeToRef('Schools/seton/scheduleInUse', 1)

  await createAndSendMorningNotification()
  await createAndSendAlertNotification()

  await require('./lunch.js').getLinks()
}

/* Send Daily Morning Notification (weekday, date, and any special events) */
async function createAndSendMorningNotification(now = new Date()) {
  const todaysDateString = firebase.getDatabaseReadableDateString(now)
  const weekdayName = now.toLocaleDateString('en-US', {
    timeZone: 'America/New_York',
    weekday: 'long',
  })
  const formattedMonthDay = now.toLocaleDateString('en-US', {
    timeZone: 'America/New_York',
    month: 'long',
    day: 'numeric',
  })
  const dayAndDateLabel = `${weekdayName}, ${formattedMonthDay}`

  console.log("Today's date: " + todaysDateString + ' (' + dayAndDateLabel + ')')

  const dates = await firebase.getDataFromRef('Dates')
  const hsHasSchool = schoolCalendar.isSchoolDay(dates, todaysDateString, weekdayName, 'highSchool')
  const esHasSchool = schoolCalendar.isSchoolDay(dates, todaysDateString, weekdayName, 'elementarySchool')
  console.log('hsHasSchool: ' + hsHasSchool)
  console.log('esHasSchool: ' + esHasSchool)

  if (!hsHasSchool && !esHasSchool) {
    console.log('Not sending morning notification because there is no school today.')
    return
  }

  const allEvents = (await firebase.getDataFromRef('Calendars/eventsArray')) || []
  const todaysEvents = getEventsForDate(allEvents, todaysDateString)

  const messagesToSend = createNotificationArray(hsHasSchool, esHasSchool, dayAndDateLabel, todaysEvents)

  if (messagesToSend.length === 0) {
    console.log('Not sending morning notification because no notification audiences matched.')
    return
  }

  try {
    const response = await admin.messaging().sendAll(messagesToSend)
    console.log('Successfully sent morning notification:', JSON.stringify(response))
  } catch (err) {
    console.log('Error sending message:', err)
  }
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
    "(('setonNotifications' in topics) || !('setonNotifications' in topics))"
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

const normalizeDateString = dateStr => {
  if (!dateStr || typeof dateStr !== 'string') return ''
  const parts = dateStr.split('-').map(p => Number(p))
  if (parts.length !== 3 || parts.some(Number.isNaN)) return dateStr
  return `${parts[0]}-${String(parts[1]).padStart(2, '0')}-${String(parts[2]).padStart(2, '0')}`
}

const getEventsForDate = (eventsArray, targetDateString) => {
  if (!eventsArray) return []
  const list = Array.isArray(eventsArray) ? eventsArray : Object.values(eventsArray)
  const normalizedTarget = normalizeDateString(targetDateString)
  return list.filter(event => event && event.title && normalizeDateString(event.date) === normalizedTarget)
}

const eventMatchesHighSchool = event => {
  const schools = (event.schools || '').trim().toLowerCase()
  return schools === '' || schools.includes('seton')
}

const eventMatchesElementarySchool = event => {
  const schools = (event.schools || '').trim().toLowerCase()
  return (
    schools === '' ||
    schools.includes('john') ||
    schools.includes('saints') ||
    schools.includes('james')
  )
}

const formatEventsSentence = events => {
  const uniqueTitles = []
  for (const event of events) {
    const title = (event.title || '').trim()
    if (title && !uniqueTitles.includes(title)) {
      uniqueTitles.push(title)
    }
  }
  if (uniqueTitles.length === 0) return ''
  if (uniqueTitles.length === 1) {
    return ` Today's event: ${uniqueTitles[0]}.`
  }
  if (uniqueTitles.length <= 3) {
    return ` Today's events: ${uniqueTitles.join(', ')}.`
  }
  const remaining = uniqueTitles.length - 3
  return ` Today's events: ${uniqueTitles.slice(0, 3).join(', ')}, and ${remaining} more.`
}

const createNotificationArray = (hsHasSchool, esHasSchool, dayAndDateLabel, todaysEvents = []) => {
  let arr = []
  const hsEvents = todaysEvents.filter(eventMatchesHighSchool)
  const esEvents = todaysEvents.filter(eventMatchesElementarySchool)

  if (hsHasSchool) {
    const body = `Today is ${dayAndDateLabel}.${formatEventsSentence(hsEvents)}`
    arr.push(
      notifications.createNotificationObject(
        'Good Morning!',
        body,
        "!('notReceivingNotifications' in topics) && ('setonNotifications' in topics && !('johnNotifications' in topics || 'saintsNotifications' in topics || 'jamesNotifications' in topics))"
      )
    )
  }

  if (esHasSchool) {
    const body = `Today is ${dayAndDateLabel}.${formatEventsSentence(esEvents)}`
    arr.push(
      notifications.createNotificationObject(
        'Good Morning!',
        body,
        "!('notReceivingNotifications' in topics) && (!('setonNotifications' in topics) && ('johnNotifications' in topics || 'saintsNotifications' in topics || 'jamesNotifications' in topics))"
      )
    )
  }

  if (hsHasSchool || esHasSchool) {
    let body = `Today is ${dayAndDateLabel}.`
    let relevantEvents = todaysEvents
    if (hsHasSchool && !esHasSchool) {
      body += ' There is no school at the elementary schools today.'
      relevantEvents = hsEvents
    } else if (!hsHasSchool && esHasSchool) {
      body += ' There is no school at Seton today.'
      relevantEvents = esEvents
    }
    body += formatEventsSentence(relevantEvents)

    arr.push(
      notifications.createNotificationObject(
        'Good Morning!',
        body,
        "(!('notReceivingNotifications' in topics) && ('setonNotifications' in topics && ('johnNotifications' in topics || 'saintsNotifications' in topics || 'jamesNotifications' in topics)))"
      )
    )
  }

  return arr
}

exports._testing = {
  getEventsForDate,
  formatEventsSentence,
  createNotificationArray,
}
