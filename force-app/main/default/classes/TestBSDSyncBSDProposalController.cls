/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Test class for BSDSyncBSDProposalController and BSDSyncBSDProposalBatchController (Sync BSD Proposal button). Broadsign Direct
                        is mocked with BSD_BSDMockHttpResponseGenerator. Test data uses only standard fields and Broadsign Direct package fields.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
@isTest
public class TestBSDSyncBSDProposalController {

    // Test method to cover  BSDSyncBSDProposalController and BSDSyncBSDProposalBatchController classes
    @isTest
    public static void testSyncBSDProposalBatchController()
    {
        // Set mock callout class 
        Test.setMock(HttpCalloutMock.class, new BSD_BSDMockHttpResponseGenerator());
        
        Account acc = new Account(Name='test');
        insert acc;
        
        Contact con = new Contact(AccountId = acc.Id, LastName = 'Test', Email='abc@123.com');
        insert con;
        
        // Initializing a list to hold Product2 records
        list<Product2> Product2InsertList = new list<Product2>();
        Product2 ast0 = new Product2(Name='Broadsign Unmatch Product Default',Screen_Id__c='0',ProductCode = 'BSD-UNMATCHED',IsActive=true);
        Product2InsertList.add(ast0);
        
        Product2 ast1 = new Product2(Name='Product 1',Screen_Id__c='1',ProductCode = '10092024-01',IsActive=true);
        Product2InsertList.add(ast1);
        
        Product2 ast2 = new Product2(Name='Product 2',Screen_Id__c='2',ProductCode = '10092024-02',IsActive=true);
        Product2InsertList.add(ast2);
        
        Product2 ast3 = new Product2(Name='Product 3',Screen_Id__c='3',ProductCode = '10092024-03',IsActive=true);
        Product2InsertList.add(ast3);
        
        Product2 ast4 = new Product2(Name='Product 4',Screen_Id__c='4',ProductCode = '10092024-04',IsActive=true);
        Product2InsertList.add(ast4);
        
        Product2 ast5 = new Product2(Name='Product 5',Screen_Id__c='5',ProductCode = '10092024-05',IsActive=true);
        Product2InsertList.add(ast5);
       
        insert Product2InsertList;
        
        list<Opportunity> insertOppList = new list<Opportunity>();
        
        Opportunity opp1 = new Opportunity(name = 'Test Opp 1',Pricebook2Id = Test.getStandardPricebookId(),Broadsign_Proposal_Id__c = 1,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Prospecting');
        insertOppList.add(opp1);
        
        Opportunity opp2 = new Opportunity(name = 'Test Opp 2',Pricebook2Id = Test.getStandardPricebookId(),Broadsign_Proposal_Id__c = 2,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Prospecting');
        insertOppList.add(opp2);
        
        insert insertOppList;
        
        // Initializing a list to hold Broadsign_Proposal_Item__c records
        list<Broadsign_Proposal_Item__c> bbpiList = new list<Broadsign_Proposal_Item__c>();
        // Creating Broadsign_Proposal_Item__c record bbpi
        Broadsign_Proposal_Item__c bbpi = new Broadsign_Proposal_Item__c(name='A',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 1,Start_Date__c =date.newInstance(2022,11, 2),
                                                             End_Date__c = date.newInstance(2022,11, 12));
        bbpiList.add(bbpi);
        
        // Creating Broadsign_Proposal_Item__c record bbpi1
        Broadsign_Proposal_Item__c bbpi1 = new Broadsign_Proposal_Item__c(name='B',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 2,Start_Date__c =date.newInstance(2022,11, 1),
                                                             End_Date__c = date.newInstance(2022,11, 14));
        bbpiList.add(bbpi1);
        
        // Creating Broadsign_Proposal_Item__c record bbpi2
        Broadsign_Proposal_Item__c bbpi2 = new Broadsign_Proposal_Item__c(name='C',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 3,Start_Date__c =date.newInstance(2022,11, 15),
                                                             End_Date__c = date.newInstance(2022,11, 25));
        bbpiList.add(bbpi2);
        // Inserting the Broadsign_Proposal_Item__c records in bbpiList
        insert bbpiList;
        
        // insert pricebook entry for the product
        list<PricebookEntry> pbeList = new list<PricebookEntry>(); 
        pbeList.add(new PricebookEntry(Product2Id = ast1.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast2.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast3.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast4.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast5.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
       
        insert pbeList;
                
        list<OpportunityLineItem> oppLineItemInsertList = new list<OpportunityLineItem>();        
        OpportunityLineItem oli1 = new OpportunityLineItem(Product2Id = ast1.id,Booking_Status__c = 'Hold',PricebookEntryId = pbeList[0].Id,
                                                           Broadsign_Proposal_Item__c = bbpi.id,OpportunityId = opp1.id, Quantity = 5,UnitPrice = 1);
        oppLineItemInsertList.add(oli1);
        
        OpportunityLineItem oli2 = new OpportunityLineItem(Product2Id = ast2.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[1].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli2);
        
        OpportunityLineItem oli3 = new OpportunityLineItem(Product2Id = ast3.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[2].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli3);
        
        OpportunityLineItem oli4 = new OpportunityLineItem(Product2Id = ast4.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[3].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli4);
        
        OpportunityLineItem oli5 = new OpportunityLineItem(Product2Id = ast5.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[4].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli5);
        insert oppLineItemInsertList;
        
                
        Test.startTest();
        BSDSyncBSDProposalBatchController sbpbc = new BSDSyncBSDProposalBatchController(1,opp1.id,'test opp name',UserInfo.getUserId());
        ID batchprocessid = database.executeBatch(sbpbc,200);   
           
        //resync so that the update Opp BSD deatils will execute in BSDSyncBSDProposalBatchController class
        ID batchprocessid1 = database.executeBatch(sbpbc,200);  
        
        //resync so that the update Opp BSD deatils will execute in BSDSyncBSDProposalBatchController class
        ID batchprocessid2 = database.executeBatch(sbpbc,200);  
        Test.stopTest();
    }
    
    
    @isTest
    public static void testSyncProposalOfOpp()
    {
        // Set mock callout class 
        Test.setMock(HttpCalloutMock.class, new BSD_BSDMockHttpResponseGenerator());
        
        Account acc = new Account(Name='test');
        insert acc;
        
        Contact con = new Contact(AccountId = acc.Id, LastName = 'Test', Email='abc@123.com');
        insert con;
        
        // Initializing a list to hold Product2 records
        list<Product2> Product2InsertList = new list<Product2>();
        Product2 ast0 = new Product2(Name='Broadsign Unmatch Product Default',Screen_Id__c='0',ProductCode = 'BSD-UNMATCHED',IsActive=true);
        Product2InsertList.add(ast0);
        
        Product2 ast1 = new Product2(Name='Product 1',Screen_Id__c='1',ProductCode = '10092024-01',IsActive=true);
        Product2InsertList.add(ast1);
        
        Product2 ast2 = new Product2(Name='Product 2',Screen_Id__c='2',ProductCode = '10092024-02',IsActive=true);
        Product2InsertList.add(ast2);
        
        Product2 ast3 = new Product2(Name='Product 3',Screen_Id__c='3',ProductCode = '10092024-03',IsActive=true);
        Product2InsertList.add(ast3);
        
        Product2 ast4 = new Product2(Name='Product 4',Screen_Id__c='4',ProductCode = '10092024-04',IsActive=true);
        Product2InsertList.add(ast4);
        
        Product2 ast5 = new Product2(Name='Product 5',Screen_Id__c='5',ProductCode = '10092024-05',IsActive=true);
        Product2InsertList.add(ast5);
       
        insert Product2InsertList;
        
        list<Opportunity> insertOppList = new list<Opportunity>();
        
        Opportunity opp1 = new Opportunity(name = 'Test Opp 1',Broadsign_Proposal_Id__c = 1,AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Prospecting');
        insertOppList.add(opp1);
        
        Opportunity opp2 = new Opportunity(name = 'Test Opp 2',Pricebook2Id = Test.getStandardPricebookId(),AccountId = acc.id,CloseDate = Date.valueOf(system.now()) +200,StageName = 'Prospecting');
        insertOppList.add(opp2);
        
        insert insertOppList;
        
        // Initializing a list to hold Broadsign_Proposal_Item__c records
        list<Broadsign_Proposal_Item__c> bbpiList = new list<Broadsign_Proposal_Item__c>();
        // Creating Broadsign_Proposal_Item__c record bbpi
        Broadsign_Proposal_Item__c bbpi = new Broadsign_Proposal_Item__c(name='A',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 1,Start_Date__c =date.newInstance(2022,11, 2),
                                                             End_Date__c = date.newInstance(2022,11, 12));
        bbpiList.add(bbpi);
        
        // Creating Broadsign_Proposal_Item__c record bbpi1
        Broadsign_Proposal_Item__c bbpi1 = new Broadsign_Proposal_Item__c(name='B',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 2,Start_Date__c =date.newInstance(2022,11, 1),
                                                             End_Date__c = date.newInstance(2022,11, 14));
        bbpiList.add(bbpi1);
        
        // Creating Broadsign_Proposal_Item__c record bbpi2
        Broadsign_Proposal_Item__c bbpi2 = new Broadsign_Proposal_Item__c(name='C',Opportunity__c = opp1.id,
                                                             Proposal_Item_Id__c = 3,Start_Date__c =date.newInstance(2022,11, 15),
                                                             End_Date__c = date.newInstance(2022,11, 25));
        bbpiList.add(bbpi2);
        // Inserting the Broadsign_Proposal_Item__c records in bbpiList
        insert bbpiList;
        
        // insert pricebook entry for the product
        list<PricebookEntry> pbeList = new list<PricebookEntry>(); 
        pbeList.add(new PricebookEntry(Product2Id = ast1.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast2.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast3.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast4.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
        pbeList.add(new PricebookEntry(Product2Id = ast5.Id,Pricebook2Id = Test.getStandardPricebookId(),UnitPrice = 100,IsActive = true,UseStandardPrice = false));
       
        insert pbeList;
                
        list<OpportunityLineItem> oppLineItemInsertList = new list<OpportunityLineItem>();        
        OpportunityLineItem oli1 = new OpportunityLineItem(Product2Id = ast1.id,Booking_Status__c = 'Hold',PricebookEntryId = pbeList[0].Id,
                                                           Broadsign_Proposal_Item__c = bbpi.id,OpportunityId = opp1.id, Quantity = 5,UnitPrice = 1);
        oppLineItemInsertList.add(oli1);
        
        OpportunityLineItem oli2 = new OpportunityLineItem(Product2Id = ast2.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[1].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli2);
        
        OpportunityLineItem oli3 = new OpportunityLineItem(Product2Id = ast3.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[2].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli3);
        
        OpportunityLineItem oli4 = new OpportunityLineItem(Product2Id = ast4.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[3].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli4);
        
        OpportunityLineItem oli5 = new OpportunityLineItem(Product2Id = ast5.id,Booking_Status__c = 'Booked',OpportunityId = opp1.id,
                                                          Quantity = 5,UnitPrice = 1, PricebookEntryId = pbeList[4].Id,Broadsign_Proposal_Item__c = bbpi.id);
        oppLineItemInsertList.add(oli5);
        insert oppLineItemInsertList;
        
        
        Test.startTest();
        try
        {
            BSDSyncBSDProposalController.syncProposalOfOpp(String.valueOf(opp1.Id));
        }
        catch (Exception e) 
        {
        }
        
        try
        {
            BSDSyncBSDProposalController.syncProposalOfOpp(String.valueOf(opp2.Id));
        }
        catch (Exception e) 
        {
        }
        Test.stopTest();
    }
}