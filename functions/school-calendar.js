if (process.env.FUNCTIONS_EMULATOR) {
  process.env.GOOGLE_APPLICATION_CREDENTIALS = './csbcprod-firebase-adminsdk-hyxgt-2cfbbece24.json'
}
const firebase = require('./firebase')

const toDateList = value => {
  if (Array.isArray(value)) return value
  if (value && typeof value === 'object') return Object.values(value)
  return []
}

exports.cleanDatesOnUpdate = async ({ after }) => {
  const val = after.val() || {}
  const {
    noElementarySchoolDays = [],
    noSchoolDays = [],
    noHighSchoolDays = [],
    startDate: startDateString = '1970-01-01',
    endDate: endDateString = '1970-01-01',
  } = val

  await ensureDatesAreBetweenStartAndEnd(
    toDateList(noElementarySchoolDays),
    startDateString,
    endDateString,
    'noElementarySchoolDays'
  )
  await ensureDatesAreBetweenStartAndEnd(
    toDateList(noSchoolDays),
    startDateString,
    endDateString,
    'noSchoolDays'
  )
  await ensureDatesAreBetweenStartAndEnd(
    toDateList(noHighSchoolDays),
    startDateString,
    endDateString,
    'noHighSchoolDays'
  )
}

exports.isSchoolDay = (dates, dateString, weekdayName, level) => {
  if (weekdayName === 'Saturday' || weekdayName === 'Sunday') {
    return false
  }

  if (!dates || typeof dates !== 'object') {
    return true
  }

  const { startDate, endDate } = dates
  if (startDate && dateString < startDate) return false
  if (endDate && dateString > endDate) return false

  const noSchoolDays = toDateList(dates.noSchoolDays)
  const snowDays = toDateList(dates.snowDays)
  if (noSchoolDays.includes(dateString) || snowDays.includes(dateString)) {
    return false
  }

  if (level === 'highSchool' && toDateList(dates.noHighSchoolDays).includes(dateString)) {
    return false
  }
  if (level === 'elementarySchool' && toDateList(dates.noElementarySchoolDays).includes(dateString)) {
    return false
  }

  return true
}

exports.isSchoolDayToday = async (level, date = new Date()) => {
  const dateString = firebase.getDatabaseReadableDateString(date)
  const weekdayName = date.toLocaleDateString('en-US', {
    timeZone: 'America/New_York',
    weekday: 'long',
  })
  const dates = await firebase.getDataFromRef('Dates')
  return exports.isSchoolDay(dates, dateString, weekdayName, level)
}

const ensureDatesAreBetweenStartAndEnd = async (dateArr, startDateString, endDateString, varName) => {
  const startDate = new Date(startDateString + 'T14:00:00.000Z')
  const endDate = new Date(endDateString + 'T14:00:00.000Z')
  const datesBetweenStartAndEnd = dateArr.filter(dateString => {
    const date = new Date(dateString + 'T14:00:00.000Z')
    return date > startDate && date < endDate
  })
  if (datesBetweenStartAndEnd.length !== dateArr.length) {
    await firebase.writeToRef('Dates/' + varName, datesBetweenStartAndEnd)
  }
}
