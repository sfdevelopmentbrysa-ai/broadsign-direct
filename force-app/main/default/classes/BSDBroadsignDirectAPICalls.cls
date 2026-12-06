/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Holds all API calls to Broadsign Direct. Reads the Broadsign Endpoint, Email and Password from the BSD API Details
                        custom metadata, logs in and returns the session cookie used by every other call. Includes the calls that read
                        the proposal items, item details, playout (day parts) and description, and update the description, for the Sync
                        BSD Proposal button, and the proposal details call for the stage sync (BSDBroadsignDirectSyncStage). The login is also
                        used by the Broadsign Proposal button and the Send Proposal to Broadsign flow action.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
global class BSDBroadsignDirectAPICalls {

    // Values used instead of the Custom Metadata record while tests run (a test can set it to null to read the real record)
    @TestVisible
    private static BSD_API_Details__mdt testApiDetails = new BSD_API_Details__mdt(Endpoint__c = 'https://bsd-test.example.com', Email__c = 'test@example.com', Password__c = 'test',
        BSC_Endpoint__c = 'https://bsc-test.example.com:10889', BSC_Token__c = 'test-token', BSC_Domain_Id__c = '1');
        
    // Read from the login reply. The new Broadsign platform stores user emails as name+dom_<domain id>@domain
    // (e.g. sfdevelopment+openmedia+dom_1136@brysa.co.uk); the old Broadsign Direct stores the plain email.
    @TestVisible private static String domainId;
    @TestVisible private static Boolean emailHasDomainSuffix = false;
    /*
     * getApiDetails
     * Reads the Broadsign Direct Endpoint, Email and Password and the Broadsign Control Endpoint, Token and Domain Id from
     * the BSD API Details custom metadata record named "Default" (or the only record, if it has another name).
     * Uses SOQL because getInstance/getAll return only the first 255 characters of a field (the BSC Token can be longer).
     *
     * @return     : BSD_API_Details__mdt record
     * @throws     : AuraHandledException when the record or one of its values is missing
     */
    public static BSD_API_Details__mdt getApiDetails() {
        BSD_API_Details__mdt details = Test.isRunningTest() ? testApiDetails : null;
        List<BSD_API_Details__mdt> allDetails;
        if (details == null) {
            allDetails = [SELECT DeveloperName, Endpoint__c, Email__c, Password__c, BSC_Endpoint__c, BSC_Token__c, BSC_Domain_Id__c FROM BSD_API_Details__mdt];
            for (BSD_API_Details__mdt record : allDetails) {
                if (record.DeveloperName == 'Default') {
                    details = record;
                }
            }
            if (details == null && allDetails.size() == 1) {
                details = allDetails[0];
            }
        }
        if (details == null || String.isBlank(details.Endpoint__c) || String.isBlank(details.Email__c) || String.isBlank(details.Password__c)) {
            throw new AuraHandledException(System.Label.BSD_API_Details_Missing);
        }
        return details;
    }

    /*
     * getEndpoint
     * Broadsign Direct base URL from BSD API Details, without a trailing "/".
     *
     * @return     : Base URL, e.g. https://direct.broadsign.com
     */
    public static String getEndpoint() {
        return getApiDetails().Endpoint__c.trim().removeEnd('/');
    }

    /**
     * Logs in to Broadsign Direct API and returns the session ID.
     *
     * @return The session ID for authentication in subsequent API calls.
     */
    global static String loginIntoBSD() {
        String sessionID = '';
        //Log in, store the session id to pass it in new api call.
        Http http = new Http();
        HttpRequest request = new HttpRequest();
        BSD_API_Details__mdt apiDetails = getApiDetails();
        request.setEndpoint(getEndpoint() + '/login');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json;charset=UTF-8');
        request.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        // Pass the email and password in the body to log in
        request.setBody(JSON.serialize(new Map<String, String>{ 'email' => apiDetails.Email__c, 'password' => apiDetails.Password__c }));
        HttpResponse response = http.send(request);
        
        //System.debug('loginIntoBSD response set-cookie=> '+response.getHeader('set-cookie'));
        
        if(response.getStatusCode() == 200) 
        {
            // Get the session id from the response header		
            String setCookieStr = response.getHeader('set-cookie') != null? response.getHeader('set-cookie') : response.getHeader('Set-Cookie');
            list<String> sessionList = setCookieStr.split(';');  
            //sessionID = sessionList[0];
            
            for (String part : sessionList) {
                part = part.trim(); // Remove whitespace
                if (part.toLowerCase().startsWith('session=')) {
                    sessionID = part;
                    break;
                }
            }    
            // Learn the email format of this Broadsign account from the logged-in user
            readLoginUser(response.getBody());        
        }
        else
        {
            throw new AuraHandledException('Log in to Broadsign Direct API failed, status code=' +response.getStatusCode());
        }
        
        return sessionID;
    }
    
    /**
     * Gets proposal item details from the Broadsign Direct API.
     * 
     * @param sessionID      - The session ID obtained from loginIntoBSD method.
     * @param proposalItemId - The ID of the proposal item to retrieve.
     * @param includeScreens - Whether to include screens in the details.
     * @return String - The proposal item details.
     */
    global static String proposalItemDetails(String sessionID,Integer proposalItemId, Boolean includeScreens)
    {
        //Create new http request with passing session id 
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/proposal_item/'+proposalItemId+'?include_screens='+includeScreens);
        request1.setMethod('GET');
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        
        HttpResponse response1 = http1.send(request1);
        //Print the success message 
        System.debug('proposalItemDetails response=> '+response1.getBody());
        
        if(response1.getStatusCode() == 200) 
        {
            return response1.getBody();
        }
        else
        {
            return 'error';
        }
    }
    
    /**
     * Gets proposal item Playout details from the Broadsign Direct API.
     * 
     * @param sessionID      - The session ID obtained from loginIntoBSD method.
     * @param proposalItemId - The ID of the proposal item to retrieve.
     * @param page  - The page of the proposal item playout to retrieve.
     * @return String - The proposal item playout details.
     */
    global static String proposalItemPlayoutDetails(String sessionID,Integer proposalItemId)
    {
        //Create new http request with passing session id 
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/proposal_item/'+proposalItemId+'/playout');
        request1.setMethod('GET');
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        
        HttpResponse response1 = http1.send(request1);
        //Print the success message 
        System.debug('proposalItemPlayoutDetails response=> '+response1.getBody());
        
        if(response1.getStatusCode() == 200) 
        {
            return response1.getBody();
        }
        else
        {
            return 'error';
        }
    }
    
    /**
     * Retrieves a list of proposal item IDs associated with a Broadsign proposal.
     *
     * @param sessionID The session ID for authentication.
     * @param proposalId The ID of the Broadsign proposal.
     * @return A list of proposal item IDs.
     */
    global static list<Integer> getProposalItemsList(String sessionID,Integer propoaslId)
    {
        list<Integer> proposalItemsList = new list<Integer>();
        Integer tempProposalItemId = 0;
        
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/'+propoaslId);
        request1.setMethod('GET');
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        
        HttpResponse response1;
        
        Integer resposeStatus  = 200;
        String resposeBody = '';
        if(!Test.isRunningTest())
        {
            response1 = http1.send(request1);
            resposeBody = response1.getBody();
            resposeStatus = response1.getStatusCode();
        }
        else
        {
            resposeBody = '{"proposal_item_id_list":[1,2,3,4,5,6],"description": "1_4_0,2_3_1","active": true,  "active_type": "ppl",  "actual_impressions": 0,  "actual_repetitions": 0,  "booking_tm": "string",  "creation_tm": "string",  "creation_user_id": 0,  "custom_cpm": 1.5,  "day_masks": {},  "dow_mask": 0,  "dynamic_screen_selection": {    "quantity": 0,    "screen_freeze_tm": "string"  },  "earliest_start_datetime_in_utc": "string", "start_date": "2022-12-05", "end_date": "2022-12-18", "end_time": "string",  "external_id": "string",  "filters": [    {}  ],  "flight_duration": 0,  "flight_type": 0,  "group_count": 0,  "id": 0,  "inventory_type": "digital",  "is_name_templatized": true,  "is_preemptible": true,  "is_processing": true,  "last_auto_rebalance_tm": "string",  "latest_end_datetime_in_utc": "string",  "mode": [    {      "active": true,      "type": "ppl",      "values": {}    }  ],  "modification_tm": "string",  "modification_user_id": 0,  "multiplier": 0,  "name": "string",  "package_id": 0,  "performance": {    "actual": 0,    "booked_cpm": 0,    "impressions_achieved": 0,    "impressions_expected": 0,    "mode": "ppl",    "projected": 0,    "total": 0  },  "performance_update_tm": "string",  "price": 0,  "priority": 0,  "proposal_goal_id": 0,  "proposal_id": 0,  "provider_id": "12345",  "reference_id": "string",  "saturation": 0,  "saturation_freeze_tm": "string",  "screen_count": 0,  "screens": [    0  ],  "slot_duration": 0,  "start_time": "string",  "status":13,  "suggested_price": "string",  "synchronized": true}';
        }

        System.debug('proposal details =>'+resposeBody);
        if(resposeStatus == 200) 
        {
            JSONParser parser = JSON.createParser(resposeBody);
            while(parser.nextToken() != null) 
            {
                //system.debug('parser.getCurrentToken() =>' + parser.getCurrentToken());
                //system.debug('parser.getText() =>' + parser.getText());
                if ((parser.getCurrentToken() == JSONToken.FIELD_NAME))
                {
                    if(parser.getText() == 'proposal_item_id_list')
                    {
                       while (parser.getCurrentToken() != JSONToken.END_ARRAY) 
                       {
                           if(parser.getCurrentToken() == JSONToken.VALUE_NUMBER_INT)
                           {
                               tempProposalItemId = Integer.valueOf(parser.getIntegerValue());
                               //System.debug(' tempScreenId =>'+tempScreenId);
                               proposalItemsList.add(tempProposalItemId);
                           }
                           parser.nextToken();
                       }
                    }
                }                         
            } 
        }
        system.debug('proposalItemsList =>'+proposalItemsList);
        
        return proposalItemsList;
    }
    
    /**
 * Get the description of a proposal using its session ID and proposal ID.
 *
 * @param sessionID     The session ID used for authentication.
 * @param proposalId    The ID of the proposal to retrieve the description for.
 * @return              The description of the proposal.
 */
    public static String getProposalDescription(String sessionID,Integer propoaslId)
    {
        string description = '';
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/'+propoaslId);
        request1.setMethod('GET');
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        
        HttpResponse response1;
        
        Integer resposeStatus  = 200;
        String resposeBody = '';
        if(!Test.isRunningTest())
        {
            response1 = http1.send(request1);
            resposeBody = response1.getBody();
            resposeStatus = response1.getStatusCode();
        }
        else
        {
            resposeBody = '{"description": "1_4_0,2_3_1","active": true,  "active_type": "ppl",  "actual_impressions": 0,  "actual_repetitions": 0,  "booking_tm": "string",  "creation_tm": "string",  "creation_user_id": 0,  "custom_cpm": 1.5,  "day_masks": {},  "dow_mask": 0,  "dynamic_screen_selection": {    "quantity": 0,    "screen_freeze_tm": "string"  },  "earliest_start_datetime_in_utc": "string",  "end_date": "string",  "end_time": "string",  "external_id": "string",  "filters": [    {}  ],  "flight_duration": 0,  "flight_type": 0,  "group_count": 0,  "id": 0,  "inventory_type": "digital",  "is_name_templatized": true,  "is_preemptible": true,  "is_processing": true,  "last_auto_rebalance_tm": "string",  "latest_end_datetime_in_utc": "string",  "mode": [    {      "active": true,      "type": "ppl",      "values": {}    }  ],  "modification_tm": "string",  "modification_user_id": 0,  "multiplier": 0,  "name": "string",  "package_id": 0,  "performance": {    "actual": 0,    "booked_cpm": 0,    "impressions_achieved": 0,    "impressions_expected": 0,    "mode": "ppl",    "projected": 0,    "total": 0  },  "performance_update_tm": "string",  "price": 0,  "priority": 0,  "proposal_goal_id": 0,  "proposal_id": 0,   "provider_id": "12345",  "reference_id": "string",  "saturation": 0,  "saturation_freeze_tm": "string",  "screen_count": 0,  "screens": [    0  ],  "slot_duration": 0,  "start_date": "string",  "start_time": "string",  "status":13,  "suggested_price": "string",  "synchronized": true}';
        }

        System.debug('proposal details =>'+resposeBody);
        if(resposeStatus == 200) 
        {
            JSONParser parser = JSON.createParser(resposeBody);
            while (parser.nextToken() != null) 
            {
                //system.debug('parser.getCurrentToken() =>' + parser.getCurrentToken());
                //system.debug('parser.getText() =>' + parser.getText());
                if ((parser.getCurrentToken() == JSONToken.FIELD_NAME))
                {
                    if(parser.getText() == 'description')
                    {
                        parser.nextToken();
                        description = parser.getText();
                        break;
                    }
                }                         
            } 
        }
        system.debug('description =>'+description);
        if(description == null || description == '' || description == 'null')
        {
            description = 'null';
        }
        return description;
    }
    
    /**
 * Get the proposal using its session ID and proposal ID.
 *
 * @param sessionID     The session ID used for authentication.
 * @param proposalId    The ID of the proposal to retrieve the details for.
 * @return              the proposal details.
 */
    global static String getProposalDetails(String sessionID,Integer propoaslId)
    {
        string description = '';
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/'+propoaslId);
        request1.setMethod('GET');
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        
        HttpResponse response1;
        
        Integer resposeStatus  = 200;
        String resposeBody = '';
        response1 = http1.send(request1);
        resposeBody = response1.getBody();
        resposeStatus = response1.getStatusCode();

        System.debug('proposal details =>'+resposeBody);
        if(resposeStatus == 200) 
        {
            return resposeBody;
        }
        
        return 'no data';
    }
    
    /**
 * Update the description of a proposal using its session ID, proposal ID, and new description.
 *
 * @param sessionID     The session ID used for authentication.
 * @param proposalId    The ID of the proposal to update.
 * @param description   The new description to set for the proposal.
 */
    public static void updateProposalDescription(String sessionID,Integer propoaslId,string description)
    {
        Http http1 = new Http();
        HttpRequest request1 = new HttpRequest();
        request1.setHeader('Content-Type', 'application/json;charset=UTF-8');
        //Set value to Cookie-session in header to authenticate the API call
        request1.setHeader('Cookie',sessionID);
        request1.setEndpoint(getEndpoint()+'/api/v1/proposal/'+propoaslId+'?autosaved=true');
        request1.setMethod('PUT');
        request1.setBody('{"description": "'+description+'"}');
        request1.setTimeout(Integer.valueOf(System.label.BSDAmendAPITimeOut));
        System.debug('request1.setBody =>'+request1.getBody());
        
        if(!Test.isRunningTest())
        {
            HttpResponse response1 = http1.send(request1);
        	System.debug('update Description response =>'+response1.getBody());
        }
    }
        /*
     * readLoginUser
     * Reads the domain id and the stored email of the logged-in user from the login reply. When the stored email has
     * "+dom_<domain id>" before the "@", this Broadsign account uses that format for every user email.
     *
     * @param body : Login response body
     */
    @TestVisible
    private static void readLoginUser(String body) {
        domainId = null;
        emailHasDomainSuffix = false;
        try {
            Map<String, Object> user = (Map<String, Object>) ((Map<String, Object>) JSON.deserializeUntyped(body)).get('user');
            if (user != null && user.get('domain_id') != null) {
                domainId = String.valueOf(user.get('domain_id'));
                emailHasDomainSuffix = String.valueOf(user.get('email')).toLowerCase().contains(domainSuffix() + '@');
            }
        } catch (Exception ex) {
            System.debug(LoggingLevel.WARN, 'BSDBroadsignDirectAPICalls: no user details in the login reply');
        }
    }

    /*
     * toBroadsignEmail
     * Returns a Salesforce user email in the format this Broadsign account stores it. Call after loginIntoBSD.
     * New platform: john@openmedia.co.uk becomes john+dom_1136@openmedia.co.uk. Old Broadsign Direct: unchanged.
     *
     * @param email : Salesforce user email
     * @return      : Email as Broadsign stores it
     */
    public static String toBroadsignEmail(String email) {
        return emailHasDomainSuffix ? addDomainSuffix(email) : email;
    }

    /*
     * addDomainSuffix
     * Adds "+dom_<domain id>" before the "@" (only once).
     *
     * @param email : Email
     * @return      : Email with the domain suffix, or the email unchanged when there is no domain id
     */
    @TestVisible
    private static String addDomainSuffix(String email) {
        if (String.isBlank(email) || String.isBlank(domainId) || !email.contains('@') || email.toLowerCase().contains(domainSuffix() + '@')) {
            return email;
        }
        Integer atIndex = email.lastIndexOf('@');
        return email.left(atIndex) + domainSuffix() + email.substring(atIndex);
    }

    /*
     * domainSuffix
     * @return : "+dom_<domain id>"
     */
    private static String domainSuffix() {
        return '+dom_' + domainId;
    }
    
}