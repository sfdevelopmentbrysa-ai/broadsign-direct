/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Controller for the Broadsign Proposal button (page BSDDirectEmbeddedProposal). Reads the Broadsign Proposal Id of the
                        Opportunity, logs in to Broadsign Direct (BSD API Details) and gets the embedded proposal link as the user who
                        clicked (login_as = user email), then opens it. Shows a popup message when there is no Proposal Id, the login fails,
                        the user is not in Broadsign or Broadsign returns an error.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
public with sharing class BSDEmbeddedDirectPageController {

    public Id recordId {get; set;}
    public String embeddedURL {get; set;}
    public Boolean haveProposalId {get; set;}
    public String popupError {get; set;}
    public String goBack {get; set;}

    /*
     * Constructor
     * Reads the Opportunity Id from the page "id" parameter.
     */
    public BSDEmbeddedDirectPageController(){
        recordId = ApexPages.currentPage().getParameters().get('id');
        goBack = '<< ';
    }

    /*
     * init
     * Runs when the page loads. Reads the Broadsign Proposal Id of the Opportunity, logs in to Broadsign Direct (BSD API
     * Details) and gets the embedded proposal link as the clicking user (login_as). Opens the proposal, or shows a popup
     * when there is no Proposal Id, the login fails, the user is not in Broadsign or Broadsign returns an error.
     *
     * @return     : Void
     */
    public void init(){
        Opportunity opportunity;
        String sessionCookie;
        String baseUrl;
        HttpRequest request = new HttpRequest();
        HttpResponse response;
        Object linkPath;
        haveProposalId = false;
       try{
            // 1. Broadsign Proposal Id of the Opportunity
            opportunity = [SELECT Broadsign_Proposal_Id__c FROM Opportunity WHERE Id = :recordId];
            if(!Schema.sObjectType.Opportunity.fields.Broadsign_Proposal_Id__c.isAccessible() || opportunity.Broadsign_Proposal_Id__c == null){
                popupError = Label.Proposal_Not_Found;
                return;
            }

            // 2. Log in to Broadsign Direct with the BSD API Details login
            try{
                sessionCookie = BSDBroadsignDirectAPICalls.loginIntoBSD();
                baseUrl = BSDBroadsignDirectAPICalls.getEndpoint();
            }catch(Exception ex){
                System.debug(LoggingLevel.ERROR, 'BSDEmbeddedDirectPageController login: ' + ex.getMessage());
            }
            if(String.isBlank(sessionCookie)){
                popupError = Label.BSD_Broadsign_Login_Failed;
                return;
            }

            // 3. Get the embedded proposal link as the clicking user (no fallback to the login account).
            //    The email is sent in the Broadsign account's format (plain, or +dom_<domain id> on the new platform).
            request.setEndpoint(baseUrl + '/api/v1/proposal/' + opportunity.Broadsign_Proposal_Id__c.longValue() + '/embedded?login_as=' + EncodingUtil.urlEncode(BSDBroadsignDirectAPICalls.toBroadsignEmail(UserInfo.getUserEmail()), 'UTF-8'));
            request.setMethod('GET');
            request.setTimeout(30000);
            request.setHeader('Accept', 'application/json');
            request.setHeader('Cookie', sessionCookie);
            response = new Http().send(request);

            if(response.getStatusCode() == 403){
                popupError = Label.BSD_Broadsign_User_Not_Found.replace('{0}', UserInfo.getUserEmail());
                return;
            }
            if(response.getStatusCode() == 200){
                linkPath = ((Map<String, Object>) JSON.deserializeUntyped(response.getBody())).get('embedded_url');
            }
            if(linkPath == null){
                popupError = (String.isBlank(response.getBody()) || response.getBody().contains('DOCTYPE')) ? Label.Generic_error : response.getBody();
                return;
            }

            // 4. Open the proposal
            embeddedURL = baseUrl + String.valueOf(linkPath);
            haveProposalId = true;
        }catch(Exception ex){
            popupError = Label.Generic_error;
            System.debug(LoggingLevel.ERROR, 'BSDEmbeddedDirectPageController.init: ' + ex.getMessage());
        }
    }
}