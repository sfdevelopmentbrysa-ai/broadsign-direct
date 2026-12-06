/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : This class is used to schedule the sync of all non ended opportunties 'Broadsign Proposal Stage' and 'Optioned Until'.
---------------------------------------------------------------------------------------------------------------------------------------------    
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
______________________________________________________________________________________________________________________________________________________________________________________________
**/
/*  
//code to run the schedule class
SchedulableContext sc = null;
BSDSyncOppBSDDetailsDaily tsc = new BSDSyncOppBSDDetailsDaily();
tsc.execute(sc);  
*/
global class BSDSyncOppBSDDetailsDaily implements Database.Batchable<SObject>,Database.AllowsCallouts,Schedulable{

        /*
     * Constructor
     * Global no-argument constructor so the installing org can create and schedule this job.
     */
    global BSDSyncOppBSDDetailsDaily() {}
    
    /**
* This method is called by the scheduler, Implements the execute method from the Schedulable interface
*
*/
    global void execute(SchedulableContext sc) 
    {    
        Integer batchSize = Integer.valueOf(System.Label.SyncOppBSDDetailsDailyBatchSize);
        
        BSDSyncOppBSDDetailsDaily smwxrbc = new BSDSyncOppBSDDetailsDaily();
        ID batchprocessid = Database.executeBatch(smwxrbc, batchSize); 
    }
    
    /**
* This method is called by the Batch, Implements the start method from the Batchable interface
*
* @return Iterable<sObject>: Opportunity records that needs to sync BSD stage and until date details. 
*/
   public Database.QueryLocator start(Database.BatchableContext bc){
      return Database.getQueryLocator('select id,name,Broadsign_Proposal_Id__c from Opportunity where Broadsign_Proposal_Id__c != null And Broadsign_Proposal_Stage__c != \'Ended\'');
   }
    
    /**
* This method is called by the Batch, Implements the Execute method from the Batchable interface
* Callouts the BSDBroadsignDirectSyncStage.syncBSDProposalStatus method for each opportunities.   
*
*/
    public void execute(Database.BatchableContext bc, List<SObject> scope) 
    {
        list<Opportunity> oppList = new list<Opportunity>();
        
        for (SObject sObj : scope) 
        {
            Opportunity opp = (Opportunity) sObj;
            oppList.add(opp);
            
            /*String batchSizeStr = System.Label.SyncBSDProposalBatchSize;
            Integer batchSize = integer.valueOf(batchSizeStr);
            if(!Test.isRunningTest())
            {
                BSDSyncBSDProposalBatchController sbpbc = new BSDSyncBSDProposalBatchController(Integer.valueOf(opp.Broadsign_Proposal_Id__c),opp.id,opp.name,'');
                ID batchprocessid = database.executeBatch(sbpbc,batchSize);   
            }*/
        }
        
        BSDBroadsignDirectSyncStage.syncBSDProposalStatus(oppList); //call this method to sync the BSD details as it should do on sync of BSD proposal.
    }
    
    /**
* Finish method to perform any final actions once all batches are processed
*/
    public void finish(Database.BatchableContext bc) {}
    
}