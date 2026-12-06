/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Scheduled four times daily (02:30, 08:30, 14:30, 20:30). Batch job that syncs BSC_Schedule__c records from Broadsign
                        Control for every Broadsign Proposal Item with a Provider Id whose start date, or one of whose schedules, falls in the
                        yesterday to tomorrow window. Makes one callout per item, upserts the active schedules on Broadsign_Schedule_Id__c and
                        sets Earliest_BSC_Schedule_Start_Date__c on the item to the first date that falls on an active day of the week.
                        Broadsign Control Endpoint, Token and Domain Id come from the BSD API Details custom metadata.
                        Batch size must be kept at 100 or below because of the callout limit per transaction (50 is used).
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
Shibani K                  V1.1            30-11-2026          Day-of-week mask now decoded Monday-first (1 = Monday ... 64 = Sunday), as confirmed by Broadsign Services, to match production.
______________________________________________________________________________________________________________________________________________________________________________________________
**/
/*//code to run the schedule class from dev console
SchedulableContext sc = null;
BSDSyncBscSchedulesBatch tsc = new BSDSyncBscSchedulesBatch();
tsc.execute(sc);
*/
global class BSDSyncBscSchedulesBatch implements Schedulable, Database.Batchable<SObject>, Database.AllowsCallouts {

    // Day names by ISO day number (1 = Monday ... 7 = Sunday)
    private static final Map<Integer, String> DAY_NAMES = new Map<Integer, String>{1 => 'Monday', 2 => 'Tuesday', 3 => 'Wednesday', 4 => 'Thursday', 5 => 'Friday', 6 => 'Saturday', 7 => 'Sunday'};

        /*
     * Constructor
     * Global no-argument constructor so the installing org can create and schedule this job.
     */
    global BSDSyncBscSchedulesBatch() {}
    
    /*
     * execute (Schedulable)
     * Runs by the scheduler at 02:30, 08:30, 14:30 and 20:30 and starts the batch with 50 records per chunk.
     *
     * @param sc   : SchedulableContext
     * @return     : Void
     */
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
    }

    /*
     * start
     * Gets the Broadsign Proposal Items with a Provider Id whose start date, or one of whose schedules, falls between
     * yesterday and tomorrow.
     *
     * @param bc   : BatchableContext
     * @return     : QueryLocator of Broadsign_Proposal_Item__c
     */
    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date fromDate = Date.today().addDays(-1);
        Date toDate = Date.today().addDays(1);
        Set<Id> pliIdsWithWindowSchedules = new Set<Id>();
        for (BSC_Schedule__c schedule : [SELECT Broadsign_Proposal_Item__c FROM BSC_Schedule__c WHERE Broadsign_Proposal_Item__c != null AND Start_Date__c >= :fromDate AND Start_Date__c <= :toDate]) {
            pliIdsWithWindowSchedules.add(schedule.Broadsign_Proposal_Item__c);
        }
        return Database.getQueryLocator([SELECT Id, Provider_Id__c FROM Broadsign_Proposal_Item__c WHERE Provider_Id__c != null AND ((Start_Date__c >= :fromDate AND Start_Date__c <= :toDate) OR Id IN :pliIdsWithWindowSchedules)]);
    }

    /*
     * execute (Batchable)
     * Gets the schedules of each Broadsign Proposal Item from Broadsign Control (one callout per item), upserts the active
     * ones on Broadsign_Schedule_Id__c and sets Earliest_BSC_Schedule_Start_Date__c on the item. All callouts run before any DML.
     *
     * @param bc   : BatchableContext
     * @param plis : Broadsign Proposal Items in this chunk
     * @return     : Void
     */
    public void execute(Database.BatchableContext bc, List<Broadsign_Proposal_Item__c> plis) {
        BSD_API_Details__mdt apiDetails = BSDBroadsignDirectAPICalls.getApiDetails();
        List<BSC_Schedule__c> toUpsert = new List<BSC_Schedule__c>();
        Map<Id, Date> pliIdVsEarliestStartDate = new Map<Id, Date>();
        List<Broadsign_Proposal_Item__c> plisToUpdate = new List<Broadsign_Proposal_Item__c>();
        HttpRequest request;
        HttpResponse response;
        List<Object> schedules;
        Map<String, Object> eachSchedule;
        BSC_Schedule__c schedule;
        Date effectiveStart;

        // Broadsign Control details from BSD API Details (custom metadata), filled in per org
        if (String.isBlank(apiDetails.BSC_Endpoint__c) || String.isBlank(apiDetails.BSC_Token__c) || String.isBlank(apiDetails.BSC_Domain_Id__c)) {
            System.debug(LoggingLevel.ERROR, 'BSDSyncBscSchedulesBatch: BSC Endpoint, BSC Token or BSC Domain Id is blank in BSD API Details - nothing synced.');
            return;
        }

        try {
            // Callouts first, no DML in between
            for (Broadsign_Proposal_Item__c pli : plis) {
                request = new HttpRequest();
                request.setEndpoint(apiDetails.BSC_Endpoint__c.trim().removeEnd('/') + '/rest/schedule/v8/by_reservable?domain_id=' + apiDetails.BSC_Domain_Id__c.trim() + '&id=' + pli.Provider_Id__c.longValue());
                request.setMethod('GET');
                request.setHeader('Content-Type', 'application/json');
                request.setHeader('Accept', 'application/json');
                request.setHeader('Authorization', 'Bearer ' + apiDetails.BSC_Token__c.trim());
                request.setTimeout(120000);
                response = new Http().send(request);

                if (response.getStatusCode() != 200) {
                    System.debug(LoggingLevel.WARN, 'BSDSyncBscSchedulesBatch non-200 for provider ' + pli.Provider_Id__c.longValue() + ': ' + response.getStatusCode());
                    continue;
                }
                schedules = (List<Object>) ((Map<String, Object>) JSON.deserializeUntyped(response.getBody())).get('schedule');
                if (schedules == null) {
                    continue;
                }

                for (Object entry : schedules) {
                    eachSchedule = (Map<String, Object>) entry;
                    if (eachSchedule.get('active') != true) {
                        continue;
                    }
                    schedule = new BSC_Schedule__c(
                        Broadsign_Schedule_Id__c = eachSchedule.get('id') != null ? Decimal.valueOf(String.valueOf(eachSchedule.get('id'))) : null,
                        Broadsign_Proposal_Item__c = pli.Id,
                        Start_Date__c = parseScheduleDate((String) eachSchedule.get('start_date')),
                        End_Date__c = parseScheduleDate((String) eachSchedule.get('end_date')),
                        Start_Time__c = (String) eachSchedule.get('start_time'),
                        End_Time__c = (String) eachSchedule.get('end_time'),
                        Days_of_the_Week_Mask__c = eachSchedule.get('day_of_week_mask') != null ? decodeDayMask(Integer.valueOf(String.valueOf(eachSchedule.get('day_of_week_mask')))) : null
                    );
                    toUpsert.add(schedule);

                    // Earliest date that falls on an active day (the start date when none is found)
                    if (schedule.Start_Date__c != null) {
                        effectiveStart = getEarliestActiveDate(schedule.Start_Date__c, schedule.End_Date__c, schedule.Days_of_the_Week_Mask__c);
                        if (effectiveStart == null) {
                            effectiveStart = schedule.Start_Date__c;
                        }
                        if (pliIdVsEarliestStartDate.get(pli.Id) == null || effectiveStart < pliIdVsEarliestStartDate.get(pli.Id)) {
                            pliIdVsEarliestStartDate.put(pli.Id, effectiveStart);
                        }
                    }
                }
            }

            if (!toUpsert.isEmpty()) {
                upsert toUpsert Broadsign_Schedule_Id__c;
            }
            for (Id pliId : pliIdVsEarliestStartDate.keySet()) {
                plisToUpdate.add(new Broadsign_Proposal_Item__c(Id = pliId, Earliest_BSC_Schedule_Start_Date__c = pliIdVsEarliestStartDate.get(pliId)));
            }
            if (!plisToUpdate.isEmpty()) {
                update plisToUpdate;
            }
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'BSDSyncBscSchedulesBatch failed: ' + e.getMessage());
        }
    }

    /*
     * finish
     * Logs the end of the sync.
     *
     * @param bc   : BatchableContext
     * @return     : Void
     */
    public void finish(Database.BatchableContext bc) {
        System.debug('BSDSyncBscSchedulesBatch: completed.');
    }

    /*
     * parseScheduleDate
     * Converts a Broadsign Control date (YYYY-MM-DD) to a Date.
     *
     * @param dateStr : Date text from the Broadsign Control response
     * @return        : Date, or null when blank
     */
    private static Date parseScheduleDate(String dateStr) {
        return String.isBlank(dateStr) ? null : Date.valueOf(dateStr);
    }

    /*
     * decodeDayMask
     * Converts the Broadsign day-of-week bitmask to day names.
     * Bits (confirmed by Broadsign Services, Nov 2026): 1 = Monday, 2 = Tuesday, 4 = Wednesday, 8 = Thursday, 16 = Friday, 32 = Saturday, 64 = Sunday.
     *
     * @param mask : day_of_week_mask from the Broadsign Control response
     * @return     : Day names separated by ";" (e.g. Monday;Wednesday;Friday), or null when no bit is set
     */
    private static String decodeDayMask(Integer mask) {
        List<String> days = new List<String>();
        if ((mask & 1) != 0) days.add('Monday');
        if ((mask & 2) != 0) days.add('Tuesday');
        if ((mask & 4) != 0) days.add('Wednesday');
        if ((mask & 8) != 0) days.add('Thursday');
        if ((mask & 16) != 0) days.add('Friday');
        if ((mask & 32) != 0) days.add('Saturday');
        if ((mask & 64) != 0) days.add('Sunday');
        return days.isEmpty() ? null : String.join(days, ';');
    }

    /*
     * getEarliestActiveDate
     * Finds the first date between the start and end date that falls on an active day. A blank day mask means every day
     * is active. E.g. a schedule from the 20th to the 25th active only on Tuesday (21st) returns the 21st.
     *
     * @param startDate : Schedule start date
     * @param endDate   : Schedule end date
     * @param dayMask   : Day names separated by ";" (e.g. Monday;Wednesday)
     * @return          : Earliest active date, or null when none is found
     */
    public static Date getEarliestActiveDate(Date startDate, Date endDate, String dayMask) {
        Set<String> activeDays = new Set<String>();
        Date cursor = startDate;
        if (String.isBlank(dayMask)) {
            return startDate;
        }
        for (String day : dayMask.split(';')) {
            if (String.isNotBlank(day)) {
                activeDays.add(day.trim());
            }
        }
        if (activeDays.isEmpty()) {
            return startDate;
        }
        while (cursor <= endDate) {
            if (activeDays.contains(DAY_NAMES.get(Integer.valueOf(Datetime.newInstance(cursor, Time.newInstance(0, 0, 0, 0)).format('u'))))) {
                return cursor;
            }
            cursor = cursor.addDays(1);
        }
        return null;
    }
}