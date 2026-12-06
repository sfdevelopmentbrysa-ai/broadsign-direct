/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Invocable action "Send Proposal to Broadsign" called by the flow Opportunity - Operations on New/Edit(After Save)
                        (Async) when an Opportunity is created. Logs in to Broadsign Direct using the BSD API Details custom metadata and
                        creates a proposal (POST /api/v1/proposal) from the Opportunity details sent by the flow. Returns the new Broadsign
                        Proposal Id, or the status code and error message. It does not update records; the flow saves the Proposal Id.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
public with sharing class BSDSendProposalAction {

    @TestVisible private static final String PROPOSAL_PATH = '/api/v1/proposal';
    @TestVisible private static final Integer MAX_PER_TRANSACTION = 99; // 100 callouts per transaction, 1 used by login
    
    /*
     * Request
     * Values the flow passes in for one Opportunity (mapped to the Broadsign proposal fields).
     */
    public class Request {
        @InvocableVariable(label='name' required=true) public String name;
        @InvocableVariable(label='description') public String description;
        @InvocableVariable(label='price') public Decimal price;
        @InvocableVariable(label='discount') public Decimal discount;
        @InvocableVariable(label='client_id') public String clientId;
        @InvocableVariable(label='client_name') public String clientName;
        @InvocableVariable(label='client_address') public String clientAddress;
        @InvocableVariable(label='contact_name') public String contactName;
        @InvocableVariable(label='contact_phone') public String contactPhone;
        @InvocableVariable(label='contact_email') public String contactEmail;
        @InvocableVariable(label='contract_id') public String contractId;
        @InvocableVariable(label='contract_number') public String contractNumber;
        @InvocableVariable(label='owner_email') public String ownerEmail;
    }

     /*
     * Result
     * Values returned to the flow: the new Proposal Id, or the status code and error message.
     */
    public class Result {
        @InvocableVariable(label='Proposal Id') public Integer proposalId;
        @InvocableVariable(label='Status Code') public Integer statusCode;
        @InvocableVariable(label='Error Message') public String errorMessage;
    }

        /*
     * send
     * Called by the flow. Logs in to Broadsign once, then creates one proposal per request.
     *
     * @param requests : Values from the flow, one per Opportunity
     * @return         : One result per request (Proposal Id or error message)
     */
    @InvocableMethod(label='Send Proposal to Broadsign'
                     description='Creates a Broadsign Direct proposal (POST /api/v1/proposal) and returns its id.'
                     category='Broadsign Direct' callout=true)
    public static List<Result> send(List<Request> requests) {
        List<Result> results = new List<Result>();
        List<Opportunity> opportunitiesToUpdate = new List<Opportunity>();
        if (requests == null || requests.isEmpty()) {
            return results;
        }

        // 1. Log in once for all flow interviews in this transaction
        String sessionCookie;
        String loginError;
        try {
            sessionCookie = BSDBroadsignDirectAPICalls.loginIntoBSD();
        } catch (Exception ex) {
            loginError = ex.getMessage();
        }

        // 2. One POST per request
        for (Integer i = 0; i < requests.size(); i++) {
            Request req = requests[i];
            Result res = new Result();
            if (req == null) {
                res.errorMessage = 'No values passed from the flow';
            } else if (String.isBlank(sessionCookie)) {
                res.errorMessage = 'Broadsign Direct login failed: ' + (loginError == null ? 'no session returned' : loginError);
            } else if (i >= MAX_PER_TRANSACTION) {
                res.errorMessage = 'Not sent: more than ' + MAX_PER_TRANSACTION + ' proposals in one transaction. Create it again.';
            } else {
                try {
                    HttpResponse response = post(buildBody(req), sessionCookie);
                    res.statusCode = response.getStatusCode();
                    if (res.statusCode == 200 || res.statusCode == 201) {
                        res.proposalId = readProposalId(response.getBody());
                        if (res.proposalId == null) {
                            res.errorMessage = 'Broadsign Direct did not return a proposal id: ' + String.valueOf(response.getBody()).left(200);
                        } else if (String.isNotBlank(req.contractId) && Pattern.matches('006[a-zA-Z0-9]{12}([a-zA-Z0-9]{3})?', req.contractId)) {
                            opportunitiesToUpdate.add(new Opportunity(Id = req.contractId, Broadsign_Proposal_Id__c = res.proposalId));
                        }
                    } else {
                        res.errorMessage = 'Broadsign Direct returned status ' + res.statusCode + ': ' + String.valueOf(response.getBody()).left(200);
                    }
                } catch (Exception ex) {
                    res.errorMessage = ex.getMessage();
                }
            }
            results.add(res);
        }
                // All callouts are done, so the Opportunities can be saved now
        if (!opportunitiesToUpdate.isEmpty()) {
            Database.update(opportunitiesToUpdate, false);
        }
        return results;
    }

        /*
     * post
     * Sends the create proposal request to Broadsign.
     *
     * @param body          : Request body (JSON)
     * @param sessionCookie : Session cookie from loginIntoBSD
     * @return              : HTTP response
     */
    private static HttpResponse post(String body, String sessionCookie) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint(BSDBroadsignDirectAPICalls.getEndpoint() + PROPOSAL_PATH);
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json;charset=UTF-8');
        request.setHeader('Cookie', sessionCookie);
        request.setTimeout(Integer.valueOf(System.Label.BSDAmendAPITimeOut));
        request.setBody(body);
        return new Http().send(request);
    }

    /*
     * buildBody
     * Builds the request body from the flow values. Blank values are sent as empty, locks are all false.
     *
     * @param req : Values from the flow
     * @return    : Request body (JSON)
     */
    @TestVisible
    private static String buildBody(Request req) {
        Map<String, Object> body = new Map<String, Object>{
            'name' => text(req.name),
            'description' => text(req.description),
            'price' => req.price == null ? 0 : req.price,
            'discount' => req.discount == null ? 0 : req.discount,
            'client_id' => text(req.clientId),
            'client_name' => text(req.clientName),
            'client_address' => text(req.clientAddress),
            'contact_name' => text(req.contactName),
            'contact_phone' => text(req.contactPhone),
            'contact_email' => text(req.contactEmail),
            'contract_id' => text(req.contractId),
            'contract_number' => text(req.contractNumber),
            'locks' => new Map<String, Boolean>{
                'book' => false, 'contact_edit' => false, 'sync_button' => false, 'hold' => false,
                'sync' => false, 'download' => false, 'edit' => false, 'delete' => false
            },
            'owner_email' => text(BSDBroadsignDirectAPICalls.toBroadsignEmail(req.ownerEmail))
        };
        return JSON.serialize(body);
    }

    /*
     * text
     * Returns an empty string instead of null.
     *
     * @param value : Text value
     * @return      : The value, or ''
     */
    private static String text(String value) {
        return value == null ? '' : value;
    }

     /*
     * readProposalId
     * Reads the new proposal id from the Broadsign response.
     *
     * @param body : Response body
     * @return     : Proposal Id, or null
     */
    @TestVisible
    private static Integer readProposalId(String body) {
        if (String.isBlank(body)) {
            return null;
        }
        try {
            Object parsed = JSON.deserializeUntyped(body);
            if (parsed instanceof Map<String, Object>) {
                Object value = ((Map<String, Object>) parsed).get('id');
                return value == null ? null : Integer.valueOf(String.valueOf(value));
            }
        } catch (Exception ex) {
            System.debug(LoggingLevel.WARN, 'BSDSendProposalAction: could not read proposal id');
        }
        return null;
    }
}