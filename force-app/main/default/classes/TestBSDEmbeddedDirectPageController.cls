/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Test class for BSDEmbeddedDirectPageController (Broadsign Proposal button). Broadsign Direct is mocked. Runs as a
                        test user with the Broadsign_User permission set (read access to Broadsign Proposal Id). Covers opening the
                        proposal as the clicking user, user not in Broadsign (403), login failure, a Broadsign error shown as returned,
                        the generic error and an Opportunity with no Proposal Id.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
@IsTest
private class TestBSDEmbeddedDirectPageController {

    private static final String TEST_EMAIL = 'bsd.button.test@example.com';

    private class BroadsignMock implements HttpCalloutMock {
        Integer loginStatus = 200;
        Integer embeddedStatus = 200;
        String errorBody = '{"message": "The resource Proposal was not found"}';
        List<HttpRequest> requests = new List<HttpRequest>();

        public HttpResponse respond(HttpRequest request) {
            requests.add(request);
            HttpResponse response = new HttpResponse();
            if (request.getEndpoint().endsWith('/login')) {
                response.setStatusCode(loginStatus);
                response.setHeader('set-cookie', 'session=abc123; Path=/; HttpOnly');
                response.setBody('{}');
                return response;
            }
            response.setStatusCode(embeddedStatus);
            response.setBody(embeddedStatus == 200 ? '{"embedded_url": "/api/v1/proposal/embedded?t=token123"}'
                : (embeddedStatus == 403 ? '"Forbidden"' : errorBody));
            return response;
        }
    }

    @TestSetup
    static void createTestData() {
        Account acc = new Account(Name = 'Test Account');
        User testUser = new User(Alias = 'bsdtest', Email = TEST_EMAIL, EmailEncodingKey = 'UTF-8', LastName = 'Broadsign Test',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_GB', TimeZoneSidKey = 'Europe/London',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id,
            UserName = 'bsd.button.test' + Datetime.now().getTime() + '@example.com');
        // Test user with the Broadsign_User permission set, as real users have it (the page needs read access to Broadsign Proposal Id)
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert testUser;
            insert new PermissionSetAssignment(AssigneeId = testUser.Id, PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Broadsign_User' LIMIT 1].Id);
        }
        insert acc;
        insert new List<Opportunity>{
            new Opportunity(Name = 'With Proposal', AccountId = acc.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30), Broadsign_Proposal_Id__c = 11468),
            new Opportunity(Name = 'No Proposal', AccountId = acc.Id, StageName = 'Prospecting', CloseDate = Date.today().addDays(30))
        };
    }

    private static BSDEmbeddedDirectPageController run(BroadsignMock mock, String oppName) {
        BSDEmbeddedDirectPageController ctrl;
        User testUser = [SELECT Id FROM User WHERE Email = :TEST_EMAIL LIMIT 1];
        Test.setMock(HttpCalloutMock.class, mock);
        Test.setCurrentPage(Page.BSDDirectEmbeddedProposal);
        ApexPages.currentPage().getParameters().put('id', [SELECT Id FROM Opportunity WHERE Name = :oppName LIMIT 1].Id);
        System.runAs(testUser) {
            ctrl = new BSDEmbeddedDirectPageController();
            Test.startTest();
            ctrl.init();
            Test.stopTest();
        }
        return ctrl;
    }

    @IsTest
    static void opensProposal() {
        BroadsignMock mock = new BroadsignMock();
        BSDEmbeddedDirectPageController ctrl = run(mock, 'With Proposal');

        Assert.isTrue(ctrl.haveProposalId, 'Proposal should open: ' + ctrl.popupError);
        Assert.areEqual(BSDBroadsignDirectAPICalls.getEndpoint() + '/api/v1/proposal/embedded?t=token123', ctrl.embeddedURL, 'Embedded URL');
        Assert.areEqual('session=abc123', mock.requests[1].getHeader('Cookie'), 'Session cookie sent');
        Assert.isTrue(mock.requests[1].getEndpoint().contains('/api/v1/proposal/11468/embedded?login_as=' + EncodingUtil.urlEncode(TEST_EMAIL, 'UTF-8')), 'Opened as the clicking user');
        Assert.areEqual('<< ', ctrl.goBack, 'Back button text');
    }

    @IsTest
    static void userNotInBroadsign() {
        BroadsignMock mock = new BroadsignMock();
        mock.embeddedStatus = 403;
        BSDEmbeddedDirectPageController ctrl = run(mock, 'With Proposal');

        Assert.isFalse(ctrl.haveProposalId, 'Popup expected');
        Assert.areEqual(Label.BSD_Broadsign_User_Not_Found.replace('{0}', TEST_EMAIL), ctrl.popupError, 'User not found message');
        Assert.areEqual(2, mock.requests.size(), 'No fallback to the login account');
    }

    @IsTest
    static void loginFails() {
        BroadsignMock mock = new BroadsignMock();
        mock.loginStatus = 401;
        BSDEmbeddedDirectPageController ctrl = run(mock, 'With Proposal');

        Assert.isFalse(ctrl.haveProposalId, 'Popup expected');
        Assert.areEqual(Label.BSD_Broadsign_Login_Failed, ctrl.popupError, 'Login failed message');
        Assert.areEqual(1, mock.requests.size(), 'Embedded call not made');
    }

    @IsTest
    static void broadsignErrorShown() {
        BroadsignMock mock = new BroadsignMock();
        mock.embeddedStatus = 404;
        BSDEmbeddedDirectPageController ctrl = run(mock, 'With Proposal');

        Assert.isFalse(ctrl.haveProposalId, 'Popup expected');
        Assert.areEqual(mock.errorBody, ctrl.popupError, 'Broadsign response shown');
    }

    @IsTest
    static void genericError() {
        BroadsignMock mock = new BroadsignMock();
        mock.embeddedStatus = 500;
        mock.errorBody = '<!DOCTYPE html><html>error</html>';
        BSDEmbeddedDirectPageController ctrl = run(mock, 'With Proposal');

        Assert.areEqual(Label.Generic_error, ctrl.popupError, 'Generic error message');
    }

    @IsTest
    static void noProposalId() {
        BSDEmbeddedDirectPageController ctrl = run(new BroadsignMock(), 'No Proposal');

        Assert.isFalse(ctrl.haveProposalId, 'Popup expected');
        Assert.areEqual(Label.Proposal_Not_Found, ctrl.popupError, 'Proposal not found message');
    }
}