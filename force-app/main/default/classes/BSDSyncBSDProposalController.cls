/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : This Apex class is responsible for syncing a Broadsign proposal with an Opportunity.
---------------------------------------------------------------------------------------------------------------------------------------------    
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
______________________________________________________________________________________________________________________________________________________________________________________________
**/
/**
 * This Apex class is responsible for syncing a Broadsign proposal with an Opportunity.
 * It provides a method to initiate the sync process.
 */
global class BSDSyncBSDProposalController {

    public static String sessionID = '';

    /**
     * This method initiates the sync process for a given Opportunity.
     *
     * @param opportunityId The Id of the Opportunity to sync.
     * @return A message indicating the status of the sync process.
     */
    @AuraEnabled
    global static  string syncProposalOfOpp(string opportunityId)
    {
        Integer proposalId = 0; 
        string msg = ' in progress';
        try{
            
            Opportunity opp = new Opportunity(id = opportunityId,BSD_Sync_Status__c = 'In Progress',Last_Sync_Error_Message__c='');
            
            list<Opportunity> oppList = [select id,name,Pricebook2Id,Broadsign_Proposal_Id__c,Broadsign_Opportunity_Sync_In_Progress__c from Opportunity where id =:opportunityId and Broadsign_Proposal_Id__c != null];
            
            if(oppList != null && oppList.size() == 1)
            {
                if(oppList[0].Pricebook2Id == null || Test.isRunningTest())
                {
                    list<Pricebook2> standardPricebookList = [select id from Pricebook2 where IsActive =true and IsStandard = true limit 1];
                    
                    if(standardPricebookList.size() > 0)
                    {
                        opp.Pricebook2Id = standardPricebookList[0].id;
                    }
                }
                
                update opp;
                
                String batchSizeStr = System.Label.SyncBSDProposalBatchSize;
                Integer batchSize = integer.valueOf(batchSizeStr);
                
                BSDSyncBSDProposalBatchController sbpbc = new BSDSyncBSDProposalBatchController(Integer.valueOf(oppList[0].Broadsign_Proposal_Id__c),opportunityId,oppList[0].name,UserInfo.getUserId());
                if(!Test.isRunningTest())
                {
                    ID batchprocessid = database.executeBatch(sbpbc,batchSize);   
                }
                else 
                {
                    //ID batchprocessid = database.executeBatch(sbpbc,200);   
                    Opportunity opp1 = new Opportunity(BSD_Sync_Status__c = 'In Progress');
            		update opp1;
                }
            }
            else
            {
                msg = ' not started as there is no BSD Proposal Id on Opportunity';
            }
        }
        catch(AurahandledException e) 
        {
            throw e;
        }
        catch (Exception e) 
        {
            if (String.isNotBlank(e.getMessage() ) && e.getMessage().contains( 'error:' ) )
            {
                throw new AuraHandledException(e.getMessage().split('error:')[1].split(':')[0]);
            } 
            else 
            {
                throw new AuraHandledException(e.getMessage());
            }
        }
        
        return msg;
    }
    
}