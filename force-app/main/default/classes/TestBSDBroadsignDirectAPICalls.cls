/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Test class for BSDBroadsignDirectAPICalls. Broadsign Direct is mocked (BSD_BSDMockHttpResponseGenerator). Covers the login,
                        the calls used by the Sync BSD Proposal button and the stage sync, and reading BSD API Details.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
______________________________________________________________________________________________________________________________________________________________________________________________
**/
@isTest
public class TestBSDBroadsignDirectAPICalls {

    @isTest
    public static void testBSDAPICalls()
    {
        // Set mock callout class
        Test.setMock(HttpCalloutMock.class, new BSD_BSDMockHttpResponseGenerator());

        BSDBroadsignDirectAPICalls.loginIntoBSD();

        BSDBroadsignDirectAPICalls.proposalItemDetails('',1,true);
        BSDBroadsignDirectAPICalls.proposalItemPlayoutDetails('sdffe',123);
        BSDBroadsignDirectAPICalls.getProposalItemsList('',1);
        BSDBroadsignDirectAPICalls.getProposalDescription('',1);
        BSDBroadsignDirectAPICalls.getProposalDetails('',1);
        BSDBroadsignDirectAPICalls.updateProposalDescription('',1,'');
    }

    @isTest
    static void apiDetailsFromCustomMetadata() {
        // real record (or the missing-details error when the org has none)
        BSDBroadsignDirectAPICalls.testApiDetails = null;
        try {
            Assert.isNotNull(BSDBroadsignDirectAPICalls.getApiDetails().Endpoint__c, 'Record found');
        } catch (AuraHandledException ex) {
            Assert.isNotNull(ex, 'No record: error expected');
        }
        // a blank value is rejected
        BSDBroadsignDirectAPICalls.testApiDetails = new BSD_API_Details__mdt(Endpoint__c = 'https://x.example.com/', Email__c = '', Password__c = 'p');
        try {
            BSDBroadsignDirectAPICalls.getApiDetails();
            Assert.fail('Blank email must fail');
        } catch (AuraHandledException ex) {
            Assert.isNotNull(ex, 'Error expected');
        }
        // trailing "/" removed from the endpoint
        BSDBroadsignDirectAPICalls.testApiDetails = new BSD_API_Details__mdt(Endpoint__c = 'https://x.example.com/', Email__c = 'a@b.com', Password__c = 'p');
        Assert.areEqual('https://x.example.com', BSDBroadsignDirectAPICalls.getEndpoint(), 'Trailing slash removed');
    }
        @isTest
    static void testEmailFormat() {
        // New platform: suffix added (only once)
        BSDBroadsignDirectAPICalls.readLoginUser('{"user": {"domain_id": 1136, "email": "api+dom_1136@brysa.co.uk"}}');
        Assert.areEqual('john+dom_1136@openmedia.co.uk', BSDBroadsignDirectAPICalls.toBroadsignEmail('john@openmedia.co.uk'), 'Suffix added');
        Assert.areEqual('john+dom_1136@openmedia.co.uk', BSDBroadsignDirectAPICalls.toBroadsignEmail('john+dom_1136@openmedia.co.uk'), 'Added only once');

        // Old platform: unchanged
        BSDBroadsignDirectAPICalls.readLoginUser('{"user": {"domain_id": 1136, "email": "api@brysa.co.uk"}}');
        Assert.areEqual('john@openmedia.co.uk', BSDBroadsignDirectAPICalls.toBroadsignEmail('john@openmedia.co.uk'), 'Unchanged');

        // No user details in the reply: unchanged
        BSDBroadsignDirectAPICalls.readLoginUser('not json');
        Assert.areEqual('john@openmedia.co.uk', BSDBroadsignDirectAPICalls.toBroadsignEmail('john@openmedia.co.uk'), 'Unchanged');
    }
}