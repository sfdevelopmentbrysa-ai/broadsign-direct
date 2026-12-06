/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 30/11/2026
Created Version       : V1.0
Description           : Test coverage for BSDSyncBscSchedulesBatch — covers Schedulable entry point,
                        happy-path upsert, inactive schedule filtering, non-200 response handling,
                        null/blank date & day-mask edge cases, and decodeDayMask bit combinations.
---------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log________________________________________________________
Modifiedby                 Version         Change Date         Purpose 

_____________________________________________________________________________________________________________________________________________
**/
@IsTest
private class TestBSDSyncBscSchedulesBatch {

    // ── Mock ─────────────────────────────────────────────────────────────────

    private class ScheduleMock implements HttpCalloutMock {
        private Integer statusCode;
        private String  body;

        ScheduleMock(Integer statusCode, String body) { this.statusCode = statusCode; this.body = body; }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private static String buildBody(Integer scheduleId, Boolean active, String startDate, String endDate, String startTime, String endTime, Integer dayMask ) {
        return JSON.serialize(new Map<String, Object>{ 'schedule' => new List<Object>{new Map<String, Object>{ 'id' => scheduleId, 'active' => active, 'start_date' => startDate, 'end_date' => endDate, 'start_time' => startTime, 'end_time' => endTime, 'day_of_week_mask' => dayMask }}});
    }

    private static BSDirect__Broadsign_Proposal_Item__c insertPLI(Decimal providerId) {
        BSDirect__Broadsign_Proposal_Item__c pli = new BSDirect__Broadsign_Proposal_Item__c( BSDirect__Provider_Id__c = providerId, BSDirect__Proposal_Item_Id__c = providerId.longValue(), BSDirect__Start_Date__c = Date.today().addDays(1) );
        insert pli;
        return pli;
    }

    // ── Tests ─────────────────────────────────────────────────────────────────

    /**
     * Schedulable entry point invokes executeBatch without throwing.
     */
    @IsTest
    static void testSchedulableExecute() {
        insertPLI(99001);
        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, buildBody(1001, true, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 62)));

        Test.startTest();
        BSDSyncBscSchedulesBatch job = new BSDSyncBscSchedulesBatch();
        job.execute((SchedulableContext) null);
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'Expected one upserted schedule');
    }

    /**
     * Happy path: active schedule → BSC_Schedule__c upserted with correct field values.
     */
    @IsTest
    static void testActiveScheduleUpserted() {
        BSDirect__Broadsign_Proposal_Item__c pli = insertPLI(99002);
        String body = buildBody(2001, true, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 31); // Mon–Fri = 1+2+4+8+16

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        List<BSDirect__BSC_Schedule__c> recs = [SELECT BSDirect__Broadsign_Schedule_Id__c, BSDirect__Broadsign_Proposal_Item__c, BSDirect__Start_Date__c, BSDirect__End_Date__c, BSDirect__Start_Time__c, BSDirect__End_Time__c, BSDirect__Days_of_the_Week_Mask__c FROM BSDirect__BSC_Schedule__c ];
        System.assertEquals(1, recs.size(), 'Expected exactly one schedule record');

        BSDirect__BSC_Schedule__c r = recs[0];
        System.assertEquals(2001, r.BSDirect__Broadsign_Schedule_Id__c, 'Schedule ID mismatch');
        System.assertEquals(pli.Id, r.BSDirect__Broadsign_Proposal_Item__c, 'PLI lookup mismatch');
        System.assertEquals(Date.newInstance(2026,7,1),  r.BSDirect__Start_Date__c, 'Start date mismatch');
        System.assertEquals(Date.newInstance(2026,7,31), r.BSDirect__End_Date__c, 'End date mismatch');
        System.assertEquals('06:00:00', r.BSDirect__Start_Time__c, 'Start time mismatch');
        System.assertEquals('23:00:00', r.BSDirect__End_Time__c, 'End time mismatch');
        System.assertEquals('Monday;Tuesday;Wednesday;Thursday;Friday', r.BSDirect__Days_of_the_Week_Mask__c, 'Day mask decode mismatch');
    }

    /**
     * Inactive schedule (active=false) must be skipped — no records upserted.
     */
    @IsTest
    static void testInactiveScheduleSkipped() {
        insertPLI(99003);
        String body = buildBody(3001, false, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 62);

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'Inactive schedule should not be upserted');
    }

    /**
     * Non-200 API response — no records upserted, no exception thrown.
     */
    @IsTest
    static void testNon200ResponseHandled() {
        insertPLI(99004);

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(500, '{"error":"internal"}'));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'Non-200 should produce no records');
    }

    /**
     * API body with null schedule array — no records upserted, no exception.
     */
    @IsTest
    static void testNullScheduleArray() {
        insertPLI(99005);
        String body = JSON.serialize(new Map<String, Object>{ 'schedule' => null });

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'Null schedule array should produce no records');
    }

    /**
     * Blank date strings — parseScheduleDate returns null; record still upserts.
     */
    @IsTest
    static void testBlankDatesHandled() {
        insertPLI(99006);
        String body = buildBody(6001, true, '', '', '06:00:00', '23:00:00', 2);

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        List<BSDirect__BSC_Schedule__c> recs = [SELECT BSDirect__Start_Date__c, BSDirect__End_Date__c FROM BSDirect__BSC_Schedule__c];
        System.assertEquals(1, recs.size(), 'Expected one record with null dates');
        System.assertEquals(null, recs[0].BSDirect__Start_Date__c, 'Start_Date__c should be null for blank input');
        System.assertEquals(null, recs[0].BSDirect__End_Date__c, 'End_Date__c should be null for blank input');
    }

    /**
     * Null day_of_week_mask — Days_of_the_Week_Mask__c should be null.
     */
    @IsTest
    static void testNullDayMask() {
        insertPLI(99007);
        String body = JSON.serialize(new Map<String, Object>{'schedule' => new List<Object>{ new Map<String, Object>{ 'id' => 7001, 'active' => true, 'start_date' => '2026-07-01', 'end_date' => '2026-07-31', 'start_time' => '06:00:00', 'end_time' => '23:00:00', 'day_of_week_mask' => null } }});

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        BSDirect__BSC_Schedule__c r = [SELECT BSDirect__Days_of_the_Week_Mask__c FROM BSDirect__BSC_Schedule__c LIMIT 1];
        System.assertEquals(null, r.BSDirect__Days_of_the_Week_Mask__c, 'Null mask should store null');
    }

    /**
     * Second upsert with the same Broadsign_Schedule_Id__c updates rather than duplicates.
     */
    @IsTest
    static void testUpsertIdempotent() {
        insertPLI(99008);
        String body = buildBody(8001, true, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 2);

        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, body));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'Re-upsert should not create duplicates');
    }

    @IsTest
    static void testDayMaskAllDays() {
        insertPLI(99009);
        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, buildBody(9001, true, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 127)));
    
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();
    
        BSDirect__BSC_Schedule__c r = [SELECT BSDirect__Days_of_the_Week_Mask__c FROM BSDirect__BSC_Schedule__c WHERE BSDirect__Broadsign_Schedule_Id__c = 9001];
        System.assertEquals('Sunday;Monday;Tuesday;Wednesday;Thursday;Friday;Saturday', r.BSDirect__Days_of_the_Week_Mask__c, 'All-days mask mismatch');
    }
    
    @IsTest
    static void testDayMaskWeekendOnly() {
        insertPLI(99010);
        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, buildBody(9002, true, '2026-07-01', '2026-07-31', '06:00:00', '23:00:00', 96))); // Sat+Sun = 32+64
    
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();
    
        BSDirect__BSC_Schedule__c r = [SELECT BSDirect__Days_of_the_Week_Mask__c FROM BSDirect__BSC_Schedule__c WHERE BSDirect__Broadsign_Schedule_Id__c = 9002];
        System.assertEquals('Sunday;Saturday', r.BSDirect__Days_of_the_Week_Mask__c, 'Weekend mask mismatch');
    }
    /**
     * No PLIs in scope — batch completes without error, zero records created.
     */
    @IsTest
    static void testNoPLIsInScope() {
        Test.setMock(HttpCalloutMock.class, new ScheduleMock(200, '{}'));
        Test.startTest();
        Database.executeBatch(new BSDSyncBscSchedulesBatch(), 50);
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM BSDirect__BSC_Schedule__c], 'No PLIs should mean no schedules');
    }
}