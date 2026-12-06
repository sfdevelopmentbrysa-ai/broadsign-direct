/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Batch job started by the Sync BSD Proposal button (BSDSyncBSDProposalController). Logs in to Broadsign Direct, gets the
                        proposal's items and, for each item, reads its status, price, dates, screens, buy type, share of voice and day parts.
                        Creates or updates the Broadsign Proposal Item records, and creates or updates one Opportunity Product per screen
                        (product matched on Screen_Id__c, or the BSD-UNMATCHED product if there is no match) with the price split across the
                        screens and the Booking Status set from the Broadsign status. Removes Opportunity Products for screens or items that
                        were cancelled or removed in Broadsign. Finally updates the Opportunity sync status, last sync date and day parts,
                        and emails the user who started the sync.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
/**
* This class is responsible for syncing Broadsign proposal items with Salesforce opportunity line items.
* It implements the Database.Batchable interface and allows callouts.
*
* @param proposalId The ID of the proposal being synced.
* @param opportunityId The ID of the opportunity associated with the proposal.
* @param opportunityName The name of the opportunity associated with the proposal.
* @param syncInitiatedUserId The ID of the user who initiated the sync.
*/
global class BSDSyncBSDProposalBatchController  implements Database.Batchable<Integer>,Database.AllowsCallouts,Database.stateful{
    /**
* Custom exception class.
*/
    public class CustomException extends Exception {}
    public String sessionId = '',opportunityName = '',dayPartsDesc = '',syncInitiatedUserId = '';
    public Integer proposalId = 0, bsdDayPartIndex = 1;
    Public Id opportunityId;
    //Public list<OpportunityLineItem> deleteRemovedPLisOlIList = new list<OpportunityLineItem>();
    //Public list<Broadsign_Proposal_Item__c> deleteRemovedPLIList = new list<Broadsign_Proposal_Item__c>();
    
    /**
* Constructor for BSDSyncBSDProposalBatchController.
*
* @param tempProposalId The ID of the proposal being synced.
* @param tempOpportunityId The ID of the opportunity associated with the proposal.
* @param tempOppName The name of the opportunity associated with the proposal.
* @param tempUserID The ID of the user who initiated the sync.
*/
    global BSDSyncBSDProposalBatchController(Integer tempProposalId,Id tempOpportunityId,String tempOppName,string tempUserID)
    {
        proposalId = tempProposalId;
        opportunityId = tempOpportunityId;
        opportunityName = tempOppName;
        syncInitiatedUserId = tempUserID;
    }
    
    /**
* Returns the list of proposal item IDs to be processed in the batch.
*
* @param BC The batchable context.
* @return The list of proposal item IDs.
*/
    Public Iterable<Integer> start(Database.BatchableContext BC)
    {
        if(Test.isRunningTest())
        {
            sessionID = 'session=.eJwlzjEOwzAIQNG7MGewTc';
        }
        else
        {
            sessionID = BSDBroadsignDirectAPICalls.loginIntoBSD();
        }
        
        return BSDBroadsignDirectAPICalls.getProposalItemsList(sessionID,proposalId);
    } 
    
    /**
* Processes the proposal items in the batch.
*
* @param BC The batchable context.
* @param proposalItemsIdList The list of proposal item IDs to be processed.
*/
    Public void execute(Database.BatchableContext BC,List<Integer> proposalItemsIdList)
    {
        system.debug('Batch execute method proposalItemsIdList => '+proposalItemsIdList + ' dayPartsDesc=>'+dayPartsDesc);
        
        Boolean oppLineItemValuesChanged;
        Decimal pricePerOLI = 0.0,price = 0.0;
        Decimal sovValFinal;
        String buyTypeFinal;
        Integer status = 0;
        String proposalDescription = '',newProposalDescription = '',pliDayParts ='';
        list<String> proposalItemsDetails = new list<String>();
        list<String> screenIdsList = new list<String>();
        list<String> allPLIscreenIdsList = new list<String>();
        list<OpportunityLineItem> upsertOliList = new list<OpportunityLineItem>();
        list<OpportunityLineItem> deleteOliList = new list<OpportunityLineItem>();
        list<Broadsign_Proposal_Item__c> insertProposalItemsList = new list<Broadsign_Proposal_Item__c>();
        map<String,OpportunityLineItem> screenIdVsProposalItemsOLI;
        map<String,id> screenIdVsProductIdMap = new map<String,id>();
        map<String,String> pliDetailsMap;  
        map<String,String> productIdVsproductNameMap = new map<String,String>();  
        map<Integer,map<String,String>> pliIdVsPLIDetailsMap = new map<Integer,map<String,String>>();  
        map<Integer,String> proposalItemIdVsStatus = new map<Integer,String>();
        map<Integer,list<String>> proposalItemIdVsScreenIdsList = new map<Integer,list<String>>();
        map<Integer,list<OpportunityLineItem>> proposalLineItemIdVsOppLineItemsMap = new map<Integer,list<OpportunityLineItem>>();
        
        list<Product2> BSDUnmatchedProductList = [select id,name from Product2 where ProductCode='BSD-UNMATCHED'];
        
        //get all the products details having screenid
        for(Product2 pdt : [select id,name,Screen_Id__c from Product2 where Screen_Id__c != null])
        {
            productIdVsproductNameMap.put(pdt.id,pdt.name);
            screenIdVsProductIdMap.put(pdt.Screen_Id__c,pdt.id);
        } 
        
        /*if(Test.isRunningTest())
{
sessionID = 'session=.eJwlzjEOwzAIQNG7MGN8ZKTWQYEcXtpBNKSJKoV4-PsY';
}
else
{
sessionID = BSDBroadsignDirectAPICalls.loginIntoBSD();
}*/
        
        map<Integer,Broadsign_Proposal_Item__c> proposalLineItemIdVsProposalItemMap = new map<Integer,Broadsign_Proposal_Item__c>();
        
        for(Broadsign_Proposal_Item__c pli: [select id,name,Proposal_Item_Id__c,Opportunity__c from Broadsign_Proposal_Item__c where Proposal_Item_Id__c In: proposalItemsIdList])
        {
            proposalLineItemIdVsProposalItemMap.put(Integer.valueOf(pli.Proposal_Item_Id__c),pli);
        }
        
        for(OpportunityLineItem oli: [select id,name,Start_Date__c,End_Date__c,Booking_Status__c,Broadsign_Proposal_Item__c,Broadsign_Proposal_Item__r.Proposal_Item_Id__c,OpportunityId,Product2.Screen_Id__c,ListPrice,UnitPrice,Quantity from OpportunityLineItem where Broadsign_Proposal_Item__r.Proposal_Item_Id__c IN:proposalItemsIdList])
        {
            if(proposalLineItemIdVsOppLineItemsMap.get(Integer.valueOf(oli.Broadsign_Proposal_Item__r.Proposal_Item_Id__c)) != null)
            {
                proposalLineItemIdVsOppLineItemsMap.get(Integer.valueOf(oli.Broadsign_Proposal_Item__r.Proposal_Item_Id__c)).add(oli);
            }
            else
            {
                proposalLineItemIdVsOppLineItemsMap.put(Integer.valueOf(oli.Broadsign_Proposal_Item__r.Proposal_Item_Id__c),new list<OpportunityLineItem>{oli});
            }
        }
        
        for(Integer proposalItemIntId : proposalItemsIdList)
        {
            oppLineItemValuesChanged = false;
            price = 0.0;
            pricePerOLI = 0.0;
            status = 0;
            pliDayParts = '';
            screenIdsList = new list<String>();
            //upsertOliList = new list<OpportunityLineItem>();
            //deleteOliList = new list<OpportunityLineItem>();
            screenIdVsProposalItemsOLI = new map<String,OpportunityLineItem>();
            pliDetailsMap = new map<String,String>();
            
            //START :: Get the Proposal item details like status,price,screens,start date,end date,...
            JSONParser parser = JSON.createParser(BSDBroadsignDirectAPICalls.proposalItemDetails(sessionID,proposalItemIntId,true));
            
            while (parser.nextToken() != null) 
            {
                if(parser.getCurrentToken() == JSONToken.FIELD_NAME)
                {
                    if(parser.getText() == 'status') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('status',parser.getText());
                    }
                    else if(parser.getText() == 'provider_id') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('provider_id',parser.getText());
                    }
                    else if(parser.getText() == 'price') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('price',parser.getText());
                    }
                    else if(parser.getText() == 'name') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('name',parser.getText());
                    }
                    else if(parser.getText() == 'start_date') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('start_date',parser.getText());
                    }
                    else if(parser.getText() == 'start_time') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('start_time',parser.getText());
                    }
                    else if(parser.getText() == 'end_date') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('end_date',parser.getText());
                    }
                    else if(parser.getText() == 'end_time') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('end_time',parser.getText());
                    }
                    else if(parser.getText() == 'is_preemptible') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('is_preemptible',parser.getText());
                    }
                    else if(parser.getText() == 'inventory_type') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('inventory_type',parser.getText());
                    }
                    else if(parser.getText() == 'saturation') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('saturation',parser.getText());
                    }
                    else if(parser.getText() == 'active_type') 
                    {
                        parser.nextToken();
                        pliDetailsMap.put('active_type',parser.getText()); // e.g. ppl, sov, takeover, goal_impressions, goal_budget
                    }
                }
                
                if(parser.getText() == 'screens') 
                {
                    while (parser.getCurrentToken() != JSONToken.END_ARRAY) 
                    {
                        if(parser.getCurrentToken() == JSONToken.VALUE_NUMBER_INT)
                        {
                            screenIdsList.add(String.valueOf(parser.getIntegerValue()));
                        }
                        parser.nextToken();
                    }
                }
                Decimal sovValue;
                
                if (parser.getCurrentToken() == JSONToken.FIELD_NAME && parser.getText() == 'mode') {
                    // move from FIELD_NAME to its value and verify it is an array
                    if (parser.nextToken() != JSONToken.START_ARRAY) {
                        parser.skipChildren();
                    } else {
                        // iterate array elements
                        while (parser.nextToken() != JSONToken.END_ARRAY) {
                            if (parser.getCurrentToken() != JSONToken.START_OBJECT) {
                                parser.skipChildren();
                                continue;
                            }
                            Boolean isActive = false;
                            
                            // walk fields within this array element
                            while (parser.nextToken() != JSONToken.END_OBJECT) {
                                if (parser.getCurrentToken() != JSONToken.FIELD_NAME) {
                                    parser.skipChildren();
                                    continue;
                                }
                                String fieldName = parser.getText();
                                JSONToken valueTok = parser.nextToken(); // move to the value
                                
                                if (fieldName == 'active' && (valueTok == JSONToken.VALUE_TRUE || valueTok == JSONToken.VALUE_FALSE)) {
                                    isActive = parser.getBooleanValue();
                                    
                                } else if (fieldName == 'values') {
                                    // only inspect values if active; otherwise skip the whole object/value
                                    if (!isActive) {
                                        parser.skipChildren();
                                        continue;
                                    }
                                    if (valueTok == JSONToken.START_OBJECT) {
                                        // read fields inside values { ... }
                                        while (parser.nextToken() != JSONToken.END_OBJECT) {
                                            String vName = parser.getText();                // FIELD_NAME
                                            JSONToken vTok = parser.nextToken();            // move to value
                                            if (vName == 'sov' && (vTok == JSONToken.VALUE_NUMBER_INT || vTok == JSONToken.VALUE_NUMBER_FLOAT)) {
                                                sovValue = parser.getDecimalValue();        // normalises int/float to Decimal
                                            } else {
                                                parser.skipChildren();                      // ignore unknown entries
                                            }
                                        }
                                    } else {
                                        parser.skipChildren(); // values not an object
                                    }
                                    
                                } else {
                                    // skip other fields like "type" safely
                                    parser.skipChildren();
                                }
                            }
                            
                            if (isActive) {
                                sovValFinal = sovValue; // capture only for the active entry
                                // if exactly one active entry is guaranteed, you could break here
                                break;
                            }
                        }
                    }
                }
                //System.debug('sovValFinal is'+sovValFinal);
            }
            System.debug('sovValFinal is'+sovValFinal);
            
            if(pliIdVsPLIDetailsMap.get(proposalItemIntId) != null)
            {
                pliIdVsPLIDetailsMap.put(proposalItemIntId,pliDetailsMap);
            }
            else
            {
                pliIdVsPLIDetailsMap.put(proposalItemIntId,new map<string,string>(pliDetailsMap));
            }
            //END :: Get the Proposal item details like status,price,screens,start date,end date,...
            system.debug('status  => '+ pliDetailsMap.get('status'));
            //If PLI Status is Cancelled then do not create the PLI or OLI's 
            if(pliDetailsMap.get('status') != '12' && pliDetailsMap.get('status') != '15' && pliDetailsMap.get('status') != '13')
            {
                if(Test.isRunningTest())
                {
                   pliDetailsMap.put('end_date',String.valueOf(system.today()+10));
                }
                
                //START :: get PLI day parts
                if(Date.valueOf(pliDetailsMap.get('end_date')) > system.today() && pliDetailsMap.get('is_preemptible') != 'true'  && (pliDetailsMap.get('status') == '11' || pliDetailsMap.get('status') == '10')){
                    
                    Map<String, Object> proposalItemPlayoutDetailsResponse = (Map<String, Object>) JSON.deserializeUntyped(BSDBroadsignDirectAPICalls.proposalItemPlayoutDetails(sessionID,proposalItemIntId));
                    // Join weekdays for multi-select picklist format
                    pliDayParts = String.join(new List<String>(getBookedWeekDaysForFirstScreen(proposalItemPlayoutDetailsResponse)), ';');
                }
                //END :: get PLI day parts
                
                //Check if the PLI already exists in the Salesforce org or does it needs to be newly inserted 
                if(proposalLineItemIdVsProposalItemMap.get(proposalItemIntId) != null)
                {
                    price = decimal.valueof(pliDetailsMap.get('price'));
                    system.debug('price => '+ price);                    
                    
                    if(price != 0.0 && screenIdsList.size() > 0)
                    {
                        pricePerOLI = price/screenIdsList.size();
                    }
                    
                    if(proposalLineItemIdVsOppLineItemsMap.get(proposalItemIntId) != null)
                    {
                        for(OpportunityLineItem oli: proposalLineItemIdVsOppLineItemsMap.get(proposalItemIntId))
                        {
                            screenIdVsProposalItemsOLI.put(oli.Product2.Screen_Id__c,oli);
                            
                            //If the OLI's screen id is not there in the BSD proposal item's screen id's 
                            //  i,e. if this screen id is removed from the proposal item then delete the OLI
                            if(!screenIdsList.contains(oli.Product2.Screen_Id__c))
                            {
                                deleteOliList.add(oli);
                            }
                        }   
                    }
                    
                    for(String screenId:screenIdsList)
                    {
                        OpportunityLineItem oli;
                        if(screenIdVsProposalItemsOLI.get(screenId) != null)
                        {
                            oli = screenIdVsProposalItemsOLI.get(screenId);
                            if(oli.UnitPrice != pricePerOLI)
                            {
                                oppLineItemValuesChanged = true;
                                oli.UnitPrice = pricePerOLI;
                            }
                            if(oli.Start_Date__c  != Date.valueOf(pliDetailsMap.get('start_date')))
                            {
                                oppLineItemValuesChanged = true;
                                oli.Start_Date__c = Date.valueOf(pliDetailsMap.get('start_date'));
                            }
                            
                            if(oli.End_Date__c  != Date.valueOf(pliDetailsMap.get('end_date')))
                            {
                                oppLineItemValuesChanged = true;
                                oli.End_Date__c = Date.valueOf(pliDetailsMap.get('end_date'));
                            }
							oppLineItemValuesChanged = true;
                        }
                        else
                        {
                            oli = new OpportunityLineItem();
                            oli.OpportunityId = proposalLineItemIdVsProposalItemMap.get(proposalItemIntId).Opportunity__c;
                            
                            oli.Start_Date__c = Date.valueOf(pliDetailsMap.get('start_date'));
                            oli.End_Date__c = Date.valueOf(pliDetailsMap.get('end_date'));
                            
                            if(screenIdVsProductIdMap.get(screenId) != null)
                            {
                                oli.Product2Id = screenIdVsProductIdMap.get(screenId);
                            }
                            else
                            {
                                if(BSDUnmatchedProductList.size() > 0)
                                {
                                    oli.Product2Id = BSDUnmatchedProductList[0].id;
                                    oli.Description = 'screen id:'+screenId+' missing in this org.'; 
                                }
                                else
                                {
                                    throw new CustomException('No product with Broadsign Direct Unmatched name found in the org.');
                                }
                            }
                            
                            //System.debug('Proposal Line Item ' + proposalLineItemIdVsProposalItemMap.get(proposalItemIntId).id);
                            oli.Broadsign_Proposal_Item__c = proposalLineItemIdVsProposalItemMap.get(proposalItemIntId).id;
                            oli.Quantity = 1;
                            oli.UnitPrice = pricePerOLI;
                            
                            oppLineItemValuesChanged = true;
                            //upsertOliList.add(oli);
                        }
                        
                        if(pliDetailsMap.get('status') == '1' &&  oli.Booking_Status__c != 'Added to proposal')
                        {
                            oppLineItemValuesChanged = true;
                            oli.Booking_Status__c = 'Added to proposal';
                        }
                        else if((pliDetailsMap.get('status') == '4' || pliDetailsMap.get('status') == '5') && oli.Booking_Status__c != 'Hold')
                        {
                            oppLineItemValuesChanged = true;
                            oli.Booking_Status__c = 'Hold';
                        }
                        else if((pliDetailsMap.get('status') == '11' || pliDetailsMap.get('status') == '10') && oli.Booking_Status__c != 'Booked')
                        {
                            oppLineItemValuesChanged = true;
                            oli.Booking_Status__c = 'Booked';
                        }
                        else if((pliDetailsMap.get('status') == '12' || pliDetailsMap.get('status') == '15' || pliDetailsMap.get('status') == '13') && oli.Booking_Status__c != 'Cancelled')
                        {
                            oppLineItemValuesChanged = true;
                            oli.Booking_Status__c = 'Cancelled';
                        }
                        else if(pliDetailsMap.get('status') == '14' && oli.Booking_Status__c != 'Ended')
                        {
                            oppLineItemValuesChanged = true;
                            oli.Booking_Status__c = 'Ended';
                        }
                        
                        system.debug('adding to upsertOliList oppLineItemValuesChanged =>' + oppLineItemValuesChanged + '  oli=>'+oli);
                        if(oppLineItemValuesChanged)
                        {
                            upsertOliList.add(oli);
                        }
                    }
                }
                else
                {
                    proposalItemIdVsStatus.put(proposalItemIntId,pliDetailsMap.get('status'));
                    proposalItemIdVsScreenIdsList.put(proposalItemIntId,screenIdsList);
                    allPLIscreenIdsList.addAll(screenIdsList);
                    
                    Broadsign_Proposal_Item__c pli = new Broadsign_Proposal_Item__c();
                    pli.Opportunity__c = opportunityId;
                    pli.Proposal_Item_Id__c = proposalItemIntId;
                    
                    pli.Name = pliDetailsMap.get('name');
                    pli.Name = pli.Name.abbreviate(80);
                    pli.Inventory_Type__c = pliDetailsMap.get('inventory_type');
                    pli.Start_Date__c = Date.valueOf(pliDetailsMap.get('start_date'));
                    pli.End_Date__c = Date.valueOf(pliDetailsMap.get('end_date'));
                    pli.Start_Time__c = pliDetailsMap.get('start_time');
                    pli.End_Time__c = pliDetailsMap.get('end_time');
                    pli.Price__c = Decimal.valueOf(pliDetailsMap.get('price'));
                    pli.Description__c = pliDetailsMap.get('name');
                    pli.Saturation__c = Decimal.valueOf(pliDetailsMap.get('saturation'));                    
                    pli.Day_Parts__c = pliDayParts != ''?pliDayParts:null;                    
                    pli.Buy_Type__c =  pliDetailsMap.get('active_type'); 
                    pli.Share_Of_Voice__c = sovValFinal;
		            pli.Status__c = Integer.valueof(pliDetailsMap.get('status'));
                    system.debug('pliDetailsMap.get(provider_id) =>'+pliDetailsMap.get('provider_id'));
                    pli.Provider_Id__c = pliDetailsMap.get('provider_id') != null && pliDetailsMap.get('provider_id') != 'null' ? Integer.valueof(pliDetailsMap.get('provider_id')):0;
                    /*pli.Booking_Type__c = 'NA';
pli.Transferable__c = true;

proposalDescription = BSDBroadsignDirectAPICalls.getProposalDescription(sessionId,proposalId);
system.debug('proposalDescription =>'+proposalDescription);

if(proposalDescription != null && proposalDescription != '')
{
for(String tempPIDetails :proposalDescription.split(','))
{
if(tempPIDetails.contains(String.ValueOf(proposalItemIntId)))
{
system.debug('tempProporsalDetails =>'+tempPIDetails);
if(tempPIDetails != null && tempPIDetails != 'null')
{
proposalItemsDetails = tempPIDetails.split('_');
system.debug('proposalItemsDetails =>'+proposalItemsDetails);

if(proposalItemsDetails[1] == '0')
{
pli.Booking_Type__c = 'NA';
}
else if(proposalItemsDetails[1] == '1')
{
pli.Booking_Type__c = 'PAID';
}
else if(proposalItemsDetails[1] == '2')
{
pli.Booking_Type__c = 'SAB';
}
else if(proposalItemsDetails[1] == '3')
{
pli.Booking_Type__c = 'GAV';
}
else if(proposalItemsDetails[1] == '4')
{
pli.Booking_Type__c = 'FOC';
}

if(proposalItemsDetails[2] == '1')
{
pli.Transferable__c = true;
}
else
{
pli.Transferable__c = false; 
}
}  

if(proposalDescription.contains(tempPIDetails+','))
{
newProposalDescription = proposalDescription.replace(tempPIDetails+',','');
}
else if(proposalDescription.contains(tempPIDetails))
{
newProposalDescription = proposalDescription.replace(tempPIDetails,'');
}
system.debug('newProposalDescription =>'+newProposalDescription);
} 
} 
}*/
                    //BSDBroadsignDirectAPICalls.updateProposalDescription(sessionID,proposalId,newProposalDescription);
                    insertProposalItemsList.add(pli);
                    system.debug('adding to insertProposalItemsList =>');
                }
                
                String productLabel = '',startAndEndDates = '',dayPartsLabel = '';
                screenIdsList.sort();
                for(String screenId: screenIdsList) {
                    String productId = screenIdVsProductIdMap.get(screenId) != null ? String.valueOf(screenIdVsProductIdMap.get(screenId)) : 'BSD - UnMatched';                    productLabel = (productIdVsproductNameMap.get(productId) != null) ? productIdVsproductNameMap.get(productId) : 'BSD - UnMatched';
                    dayPartsLabel = pliDayParts != ''? (' - '+pliDayParts):'';
                    startAndEndDates = pliDetailsMap.get('start_date') +' '+ pliDetailsMap.get('start_time') + ' to ' +pliDetailsMap.get('end_date')+ ' ' +pliDetailsMap.get('end_time');
                    
                    dayPartsDesc += String.valueOf(bsdDayPartIndex) + '. ' + productLabel +' - '+ startAndEndDates + ' ' + dayPartsLabel + '\n';
                    bsdDayPartIndex += 1;
                }
                //system.debug('dayPartsDesc =>'+dayPartsDesc);
            }
            else
            {
                system.debug('adding to delete OLI list =>'+proposalLineItemIdVsOppLineItemsMap.get(proposalItemIntId));
                //if PLI Status is cancelled then delete all OLI's of the PLI present in salesforce org.
                if(proposalLineItemIdVsOppLineItemsMap.get(proposalItemIntId) != null)
                {
                    deleteOliList.addAll(proposalLineItemIdVsOppLineItemsMap.get(proposalItemIntId));
                }
            }
        }
        
        system.debug('insertProposalItemsList size =>'+insertProposalItemsList.size());
        if(insertProposalItemsList != null && !insertProposalItemsList.isEmpty())
        {
            insert insertProposalItemsList;
            
            for(Broadsign_Proposal_Item__c pli: insertProposalItemsList)
            {
                Integer tempPlIId = Integer.valueOf(pli.Proposal_Item_Id__c);
                pricePerOLI = 0.0;
                if(pli.Price__c != 0.0 && proposalItemIdVsScreenIdsList.get(tempPlIId).size() > 0)
                {
                    pricePerOLI = pli.Price__c/proposalItemIdVsScreenIdsList.get(tempPlIId).size();
                }
                
                for(String screenId: proposalItemIdVsScreenIdsList.get(tempPlIId))
                {
                    system.debug('screenId =>'+screenId);
                    OpportunityLineItem oli = new OpportunityLineItem();
                    oli.Broadsign_Proposal_Item__c  = pli.id;
                    oli.OpportunityId = opportunityId;
                    if(screenIdVsProductIdMap.get(screenId) != null)
                    {
                        oli.Product2Id = screenIdVsProductIdMap.get(screenId);
                    }
                    else
                    {
                        if(BSDUnmatchedProductList.size() > 0)
                        {
                            oli.Product2Id = BSDUnmatchedProductList[0].id;
                            oli.Description = 'screen id:'+screenId+' missing in this org.'; 
                        }
                        else
                        {
                            throw new CustomException('No product with Broadsign Direct Unmatched name found in the org.');
                        }   
                    }
                    //oli.PricebookEntryId = productIdVsPricebookIdMap.get(oli.Product2Id);
                    oli.Quantity = 1;
                    oli.UnitPrice = pricePerOLI;  
                    oli.Start_Date__c = Date.valueOf(pliDetailsMap.get('start_date'));
                    oli.End_Date__c = Date.valueOf(pliDetailsMap.get('end_date'));
                    
                    if(proposalItemIdVsStatus.get(tempPlIId) == '1')
                    {
                        oli.Booking_Status__c = 'Added to proposal';
                    }
                    else if(proposalItemIdVsStatus.get(tempPlIId) == '4' || proposalItemIdVsStatus.get(tempPlIId) == '5')
                    {
                        oli.Booking_Status__c = 'Hold';
                    }
                    else if(proposalItemIdVsStatus.get(tempPlIId) == '11' || proposalItemIdVsStatus.get(tempPlIId) == '10')
                    {
                        oli.Booking_Status__c = 'Booked';
                    }
                    else if(proposalItemIdVsStatus.get(tempPlIId) == '12' || proposalItemIdVsStatus.get(tempPlIId) == '15' || proposalItemIdVsStatus.get(tempPlIId) == '13')
                    {
                        oli.Booking_Status__c = 'Cancelled';
                    }
                    else if(pliDetailsMap.get('status') == '14')
                    {
                        oppLineItemValuesChanged = true;
                        oli.Booking_Status__c = 'Ended';
                    }
                    upsertOliList.add(oli);
                    system.debug('oli=>'+oli);
                }
            }
        }
        else
        {
            //Incase of change in name,dates,price,.. update the PLI details in salesforce
            list<Broadsign_Proposal_Item__c> pliUpdateList = new list<Broadsign_Proposal_Item__c>();
            for(Integer proposalItemIntId : proposalItemsIdList)
            {
                Broadsign_Proposal_Item__c pli = new Broadsign_Proposal_Item__c();
                pli.id = proposalLineItemIdVsProposalItemMap.get(proposalItemIntId).id;
                pli.Opportunity__c = opportunityId;
                pli.Proposal_Item_Id__c = proposalItemIntId;
                pli.Name = pliIdVsPLIDetailsMap.get(proposalItemIntId).get('name');
                pli.Name = pli.Name.abbreviate(80);
                pli.Inventory_Type__c = pliIdVsPLIDetailsMap.get(proposalItemIntId).get('inventory_type');
                pli.Start_Date__c = Date.valueOf(pliIdVsPLIDetailsMap.get(proposalItemIntId).get('start_date'));
                pli.End_Date__c = Date.valueOf(pliIdVsPLIDetailsMap.get(proposalItemIntId).get('end_date'));
                pli.Start_Time__c = pliDetailsMap.get('start_time');
                pli.End_Time__c = pliDetailsMap.get('end_time');
                pli.Price__c = Decimal.valueOf(pliIdVsPLIDetailsMap.get(proposalItemIntId).get('price'));
                pli.Description__c = pliIdVsPLIDetailsMap.get(proposalItemIntId).get('name');
                pli.Saturation__c =Decimal.valueOf(pliIdVsPLIDetailsMap.get(proposalItemIntId).get('saturation'));
                pli.Day_Parts__c = pliDayParts != ''?pliDayParts:null;
                pli.Buy_Type__c = pliDetailsMap.get('active_type');
                pli.Share_Of_Voice__c = sovValFinal;
		        pli.Status__c = Integer.valueof(pliDetailsMap.get('status'));                
                pli.Provider_Id__c = pliDetailsMap.get('provider_id') != null && pliDetailsMap.get('provider_id') != 'null' ? Integer.valueof(pliDetailsMap.get('provider_id')):0;
                 //system.debug('pli.Name =>'+pli.Name);
                pliUpdateList.add(pli);
            }
            
            system.debug('pliUpdateList size =>'+pliUpdateList.size());
            if(pliUpdateList != null && !pliUpdateList.isEmpty() && !Test.isRunningTest())
            {
                update pliUpdateList;
            }
        }
        
        Boolean failure = false;
        String errorMessage = '';
        
        if(upsertOliList != null && !upsertOliList.isEmpty())
        {
            system.debug('upsertOliList size =>'+upsertOliList.size());
            if(!Test.isRunningTest()){
                List<Database.UpsertResult> upsertResults = Database.upsert(upsertOliList, false);
                for (Integer i = 0; i < upsertResults.size(); i++) {
                    OpportunityLineItem oli = upsertOliList[i];  
                    
                    Database.UpsertResult upsertResult = upsertResults[i];
                    
                    for (Database.Error err : upsertResult.errors) {
                        failure = true;
                        errorMessage += 'Opportunity Product for ' + ((productIdVsproductNameMap.get(oli.Product2Id) != null) ? productIdVsproductNameMap.get(oli.Product2Id) : oli.Product2Id) + ' product, has error: '+err.message + '.';
                    }
                }
            }
            if (failure) {
                //START :: Update opportunity BSD_Sync_Status__c to completed, need to update Last_Sync_Date__c as it will trigger to get the BSD proposal status on Opportunity
                Opportunity opp = new Opportunity(id=opportunityId,BSD_Sync_Status__c = 'Error',Last_Sync_Date__c = system.now(),Last_Sync_Error_Message__c = errorMessage);
                update opp;
                //END :: Update opportunity BSD_Sync_Status__c to completed, need to update Last_Sync_Date__c as it will trigger to get the BSD proposal status on Opportunity
            }
        }
        
        if(deleteOliList != null && !deleteOliList.isEmpty())
        {
            system.debug('deleting olis =>'+deleteOliList);
            delete deleteOliList;
        }
    }
    
    /**
* Returns the name of the day of the week (e.g., Monday, Tuesday) for a given ISO 8601 datetime string.
* 
* @param isoDateTimeStr ISO 8601 datetime string (e.g. "2025-07-29T05:25:19.455Z")
* @return String representing the day of the week
*/
    public static String getDayOfWeekFromIsoDate(String isoDateTimeStr) {
        // Parse input into Datetime
        Datetime dt = Datetime.valueOfGmt(isoDateTimeStr);
        
        // Get ISO day of week (1 = Monday, 7 = Sunday)
        Integer isoDayNum = Integer.valueOf(dt.format('u'));
        
        // Map using ISO-8601 day index
        Map<Integer, String> dayNames = new Map<Integer, String>{1 => 'Monday', 2 => 'Tuesday', 3 => 'Wednesday', 4 => 'Thursday', 5 => 'Friday', 6 => 'Saturday', 7 => 'Sunday'};
            
            return dayNames.get(isoDayNum);
    }
    
    /**
* Returns the set of weekday names (e.g. Monday, Tuesday) on which the first screen in the response has scheduled playout slots.
*
* @param apiResponse The parsed JSON response from the /api/v1/proposal/proposal_item/{id}/playout endpoint, deserialised using JSON.deserializeUntyped.
* @return A set of weekday names (e.g. Monday, Tuesday) representing the days on which the first screen has scheduled slots.
*/
    public static Set<String> getBookedWeekDaysForFirstScreen(Map<String, Object> apiResponse) {
        Set<String> uniqueDates = new Set<String>();
        Set<String> bookedWeekdays = new Set<String>();
        List<Object> screens = (List<Object>) apiResponse.get('screens');
        Map<Integer, String> dayNames = new Map<Integer, String>{1 => 'Monday', 2 => 'Tuesday', 3 => 'Wednesday', 4 => 'Thursday', 5 => 'Friday', 6 => 'Saturday', 7 => 'Sunday'};
                    
        if (screens == null || screens.isEmpty()) return bookedWeekdays;
        
        Map<String, Object> firstScreen = (Map<String, Object>) screens[0];
        List<Object> breakdown = (List<Object>) firstScreen.get('breakdown');
        if (breakdown == null) return bookedWeekdays;
        
        for (Object slotObj : breakdown) {
            if (uniqueDates.size() >= 7) break;
            
            Map<String, Object> slot = (Map<String, Object>) slotObj;
            if (!slot.containsKey('start')) continue;
            
            String startStr = (String) slot.get('start');
            String dateOnly = startStr.substring(0, 10); // yyyy-MM-dd
            uniqueDates.add(dateOnly);
        }
        
        for (String dateStr : uniqueDates) {
            bookedWeekdays.add(getDayOfWeekFromIsoDate(dateStr+' 00:00:00'));
        }
        
        return bookedWeekdays;
    }
    
    /**
* This is responsible for finishing the batch process.
* It performs various tasks such as deleting PLIs and OLIs, updating opportunity status,
* and sending a completion email.
*
* @param BC The batchable context.
*/
    Public void finish(Database.BatchableContext BC)
    {
        system.debug('executing final opportunityId =>'+opportunityId);
        list<OpportunityLineItem> deleteRemovedPLisOlIList = new list<OpportunityLineItem>();
        list<Broadsign_Proposal_Item__c> deleteRemovedPLIList = new list<Broadsign_Proposal_Item__c>();
        
        //STRAT :: If PLI is removed then delete the PLI and OLI's. 
        /*if(Test.isRunningTest())
{
sessionID = 'session=.eJwlzjEOwzAIQNG7MGewTcCQy0QGg9I1aaaqd2-kzl9P-h_Y84zrgO193rHA_pqwgc_RRJkaW6shXJBkmJXIWjpzn56DZkYQYtiTCzVXzh7JPBFHN_KQYDRNfUDjbsylt4EZKJKWmk7rilxTDWdOda0m5IrIsMB9xfmfESKqAt8fnuEwUw.Dh54zg.CN8ZKTWQYEcXtpBNKSJKoV4-PsY; HttpOnly; Path=/';
}
else
{
sessionID = BSDBroadsignDirectAPICalls.loginIntoBSD();
}*/
        
        list<Integer> proposalItemsIdList = BSDBroadsignDirectAPICalls.getProposalItemsList(sessionID,proposalId);
        
        for(Broadsign_Proposal_Item__c pli: [select id,name,Proposal_Item_Id__c,Opportunity__c from Broadsign_Proposal_Item__c where Opportunity__c =: opportunityId])
        {
            //system.debug('Opp BSD PLI => '+Integer.valueOf(pli.Proposal_Item_Id__c));
            if(!proposalItemsIdList.contains(Integer.valueOf(pli.Proposal_Item_Id__c)))
            {
                deleteRemovedPLIList.add(pli);
                //System.debug('Delete PLI =>'+pli);
            }
        }
        
        if(deleteRemovedPLIList != null && !deleteRemovedPLIList.isEmpty())
        {
            for(OpportunityLineItem oli: [select id,name,Booking_Status__c,Broadsign_Proposal_Item__c,OpportunityId,Product2.Screen_Id__c,ListPrice,UnitPrice,Quantity from OpportunityLineItem where Broadsign_Proposal_Item__c IN:deleteRemovedPLIList])
            {
                deleteRemovedPLisOlIList.add(oli);
            }
        }
        system.debug('executing final=> deleteRemovedPLisOlIList.size() =>'+deleteRemovedPLisOlIList.size()+' deleteRemovedPLIList=> '+deleteRemovedPLIList.size());
        
        if(deleteRemovedPLisOlIList != null && !deleteRemovedPLisOlIList.isEmpty())
        {
            delete deleteRemovedPLisOlIList;
        }
        
        if(deleteRemovedPLIList != null && !deleteRemovedPLIList.isEmpty())
        {
            delete deleteRemovedPLIList;
        }
        //END :: If PLI is removed then delete the PLI and OLI's. 
        
        //START :: send sync complition email
        list<Opportunity> oppList = [select id,name,BSD_Sync_Status__c,Last_Sync_Error_Message__c from Opportunity where id =:opportunityId and Broadsign_Proposal_Id__c != null];
        if(syncInitiatedUserId != null && syncInitiatedUserId != ''){
            User usr = [select id,name,Email from User where id=:syncInitiatedUserId];
            String body = 'Hello ' +usr.name + ', \n\n'+'The BSD Sync is completed on Opportunity: ' + opportunityName+'.\n';
            
            if(oppList[0].BSD_Sync_Status__c == 'Error')
            {
                body += 'Last Sync Error Message: ' + oppList[0].Last_Sync_Error_Message__c + '\n\n';
            }
            else
            {
                //START :: Update opportunity BSD_Sync_Status__c to completed, need to update Last_Sync_Date__c as it will trigger to get the BSD proposal status on Opportunity
                Opportunity opp = new Opportunity(id=opportunityId,BSD_Sync_Status__c = 'Completed',Last_Sync_Date__c=system.now(),Last_Sync_Error_Message__c='',BSD_Day_Parts__c=dayPartsDesc);
                update opp;
                //END :: Update opportunity BSD_Sync_Status__c to completed, need to update Last_Sync_Date__c as it will trigger to get the BSD proposal status on Opportunity
                
                body += 'Total BSD Proposal items synced: ' + proposalItemsIdList.size() + '\n\n';
            }        
            
            body += 'Thanks.';
            
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            String[] toAddresses = new String[] {usr.Email};
                mail.setToAddresses(toAddresses);
            mail.setSubject('Broadsign direct sync completed on Opportunity: '+ opportunityName);
            
            
            mail.setPlainTextBody(body);
            
            if(!Test.isRunningTest())
            {
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] {mail});
            }   
        }
        //END :: send sync complition email
    }   
}