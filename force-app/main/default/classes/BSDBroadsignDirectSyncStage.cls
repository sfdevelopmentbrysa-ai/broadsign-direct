/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa 
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Apex Class for Syncing the proposal stage on Opportunity
---------------------------------------------------------------------------------------------------------------------------------------------    
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose 
___________________________________________________________________________________________________________________________________________________________________________________________
**/
global class BSDBroadsignDirectSyncStage{
    
    /**
* This method is used to update "Broadsign Proposal Stage" on oppotunity
* 
* @param opportunityList - list of opportunities to update "Broadsign Proposal Stage"
*/
    @InvocableMethod(Label='Sync BSD Proposal Stage On Opportunity')
    global static void syncBSDProposalStatus(List<Opportunity> opportunityList) {
        Integer status = 0;
        string resposeBody = '',holdExpiryDateTime = '',proposalStartDate = '';        
        String sessionID = BSDBroadsignDirectAPICalls.loginIntoBSD();
        List<Opportunity> updateOppList = new list<Opportunity>();
        
        for(Opportunity opp : opportunityList)
        {
            if(opp.Broadsign_Proposal_Id__c != null)
            {
                status = 0;
                holdExpiryDateTime = '';
                proposalStartDate = '';
                system.debug('opp.Broadsign_Proposal_Id__c =>'+opp.Broadsign_Proposal_Id__c);
                resposeBody = BSDBroadsignDirectAPICalls.getProposalDetails(sessionID,Integer.ValueOf(opp.Broadsign_Proposal_Id__c));
                
                if(resposeBody != 'no data')
                {
                    //START :: Parse and get the Status of Proposal
                    JSONParser parser = JSON.createParser(resposeBody);
                    while (parser.nextToken() != null) 
                    {
                        if ((parser.getCurrentToken() == JSONToken.FIELD_NAME))
                        {
                            if(parser.getText() == 'status')
                            {
                                parser.nextToken();
                                status = parser.getIntegerValue();
                            }
                            else if(parser.getText() == 'hold_expiry_tm')
                            {
                                parser.nextToken();
                                holdExpiryDateTime = parser.getText();
                            }
                            else if(parser.getText() == 'start_date')
                            {
                                parser.nextToken();
                                proposalStartDate = parser.getText();
                            }
                            
                            if(status != 0 && holdExpiryDateTime != '' && proposalStartDate != '')
                            {
                                break;
                            }
                        }                         
                    } 
                    
                    //END :: Parse and get the Status of Proposal
                    
                    system.debug('status =>'+status + ' holdExpiryDateTime=>'+holdExpiryDateTime);
                    
                    Opportunity updatingOpp = new Opportunity(id=opp.id);
                    
                    switch on status 
                    {
                        when 1 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Saved';
                        } 
                        when 4 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Held';
                            if(holdExpiryDateTime != null && holdExpiryDateTime != '' && holdExpiryDateTime != 'null')
                            {
                                updatingOpp.Optioned_Until__c = DateTime.valueOf(holdExpiryDateTime);  
                               
                            }
                        } 
                        when 5 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Partially Held';
                            if(holdExpiryDateTime != null && holdExpiryDateTime != '' && holdExpiryDateTime != 'null')
                            {
                                updatingOpp.Optioned_Until__c = DateTime.valueOf(holdExpiryDateTime);   
                            }
                        } 
                        when 9 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Booked';
                        }
                        when 10 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Submitted';
                        } 
                        when 11 {
                            if(proposalStartDate != null && proposalStartDate != '' && proposalStartDate != 'null')
                            {
                                Date parsedBSDProposalStartDate = Date.valueOf(proposalStartDate);
                                if(parsedBSDProposalStartDate > system.today())
                                {
                                    updatingOpp.Broadsign_Proposal_Stage__c = 'Booked';
                                }
                                else
                                {
                                    updatingOpp.Broadsign_Proposal_Stage__c = 'Live';
                                }
                            }
                        } 
                        when 13 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Held Cancelled';
                        } 
                        when 14 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Ended';
                        } 
                        when 15 {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Cancelling';
                        } 
                        when else {
                            updatingOpp.Broadsign_Proposal_Stage__c = 'Error Need Resync';
                        }
                    }   
                    
                    if(holdExpiryDateTime == 'null')
                    {
                        updatingOpp.Optioned_Until__c = null;
                    }
                    updatingOpp.Skip_Validation_Rules__c = true;
                    updateOppList.add(updatingOpp);
                }                
            }
        }
        
        if(updateOppList.size() > 0)
        {
            system.debug('updateOppList =>'+updateOppList);
            //Calling BSDBroadsignDirectSyncStage to update the opportunity
            UpdateOpportunityDetailsQueueable sbpQueueable = new UpdateOpportunityDetailsQueueable(updateOppList);
            
            // Enqueue the queueable job
            System.enqueueJob(sbpQueueable);  
        }
    }
    
    // Inner class for Queueable job
    public class UpdateOpportunityDetailsQueueable implements Queueable  {
        List<Opportunity> updateOppList;
        
        /**
* This constructor is used to get the list to update oppotunity asynchronusly
* 
* @param opportunityList - list of opportunities to update 
*/
        public UpdateOpportunityDetailsQueueable(List<Opportunity> tempOppList) {
            this.updateOppList = tempOppList;
        }
        
        /**
* This method is used to update list of oppotunity asynchronusly
* 
* @param opportunityList - list of opportunities to update
*/
        public void execute(QueueableContext qc) {       
            system.debug('updateOppList =>'+updateOppList);
            if(updateOppList.size() > 0)
            {
                update updateOppList;
                // reupdate opportunity to untick  Skip_Validation_Rules__c so that the Vallidation rules execute correctly for next edit.
                for(Opportunity opp: updateOppList)
                {
                    opp.Skip_Validation_Rules__c = false;
                }
                update updateOppList;            
            }
        }
    }
}