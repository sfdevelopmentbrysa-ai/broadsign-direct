/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : This class is used to do test covearge of SyncBSDProposalBatchController class and BSDBroadsignDirectSyncStage class
---------------------------------------------------------------------------------------------------------------------------------------------    
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
______________________________________________________________________________________________________________________________________________________________________________________________
**/
@isTest
public class TestBSDSyncOppBSDDetailsDaily {

    @isTest
    public static void TestBSDSyncOppBSDDetailsDaily()
    {
        // Set mock callout class 
        Test.setMock(HttpCalloutMock.class, new BSD_BSDMockHttpResponseGenerator());
        
        Account acc = new Account(Name='test', Type = 'Landlord');
        insert acc;
        
        Contact con = new Contact(AccountId = acc.Id, LastName = 'Test', Email='abc@123.com');
        insert con;
        
        list<Opportunity> insertOppList = new list<Opportunity>();
        
        Opportunity opp1 = new Opportunity(name = 'Test Opp 1',Broadsign_Proposal_Id__c = 1,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp1);
        
        Opportunity opp2 = new Opportunity(name = 'Test Opp 2',Broadsign_Proposal_Id__c = 2,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp2);
        
        Opportunity opp3 = new Opportunity(name = 'Test Opp 3',Broadsign_Proposal_Id__c = 3,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp3);
        
        Opportunity opp4 = new Opportunity(name = 'Test Opp 4',Broadsign_Proposal_Id__c = 4,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp4);
        
        Opportunity opp5 = new Opportunity(name = 'Test Opp 5',Broadsign_Proposal_Id__c = 5,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp5);
        
        Opportunity opp6 = new Opportunity(name = 'Test Opp 6',Broadsign_Proposal_Id__c = 6,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp6);
        
        Opportunity opp7 = new Opportunity(name = 'Test Opp 7',Broadsign_Proposal_Id__c = 7,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp7);
        
        Opportunity opp8 = new Opportunity(name = 'Test Opp 8',Broadsign_Proposal_Id__c = 8,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Proposal');
        insertOppList.add(opp8);
        
        insert insertOppList;
                    
        //code to run the schedule class
        SchedulableContext sc = null;
        BSDSyncOppBSDDetailsDaily tsc = new BSDSyncOppBSDDetailsDaily();
        tsc.execute(sc); 
    }
}