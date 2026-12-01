/**
--------------------------------------------------------------------------------------------------------------------------------------------
Created By            : Brysa
Created Date          : 03/11/2026
Created Version       : V1.0
Description           : Test class for BSD_SendProposalAction. Broadsign Direct is mocked. Covers creating a proposal (POST /api/v1/proposal
                        with the session cookie and the mapped Opportunity values, locks all false, no category_ids), a Broadsign error
                        response, login failure, a null request, and the helper methods that build the request body and read the Proposal Id.
--------------------------------------------------------------------------------------------------------------------------------------------
___________________________________________________________________________Change Log_________________________________________________________________________________________________________

Modifiedby                 Version         Change Date         Purpose
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
______________________________________________________________________________________________________________________________________________________________________________________________
**/
@IsTest
private class TestBSD_SendProposalAction {

    private class BroadsignMock implements HttpCalloutMock {
        Integer loginStatus = 200;
        Integer createStatus = 201;
        String createBody = '{"id": 12345, "name": "Test", "status": 1}';
        List<HttpRequest> creates = new List<HttpRequest>();

        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            if (request.getEndpoint().endsWith('/login')) {
                response.setStatusCode(loginStatus);
                response.setHeader('set-cookie', 'session=abc123; Path=/; HttpOnly');
                response.setBody('{}');
                return response;
            }
            creates.add(request);
            response.setStatusCode(createStatus);
            response.setBody(createBody);
            return response;
        }
    }

    private static BSD_SendProposalAction.Request sample() {
        BSD_SendProposalAction.Request req = new BSD_SendProposalAction.Request();
        req.name = 'Test Opp';
        req.description = 'Test proposal';
        req.price = 1500;
        req.discount = 0;
        req.clientId = '001000000000001AAA';
        req.clientName = 'Doe Company';
        req.clientAddress = 'Montreal, Canada';
        req.contractId = '006000000000001AAA';
        req.ownerEmail = 'sarah@example.com';
        return req;
    }

    @IsTest
    static void createsProposal() {
        BroadsignMock mock = new BroadsignMock();
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        List<BSD_SendProposalAction.Result> results = BSD_SendProposalAction.send(new List<BSD_SendProposalAction.Request>{ sample() });
        Test.stopTest();

        Assert.areEqual(12345, results[0].proposalId, 'Proposal id returned');
        Assert.areEqual(201, results[0].statusCode, 'Status returned');
        Assert.isNull(results[0].errorMessage, 'No error');

        HttpRequest create = mock.creates[0];
        Assert.areEqual('POST', create.getMethod(), 'POST');
        Assert.isTrue(create.getEndpoint().endsWith('/api/v1/proposal'), 'Create endpoint');
        Assert.areEqual('session=abc123', create.getHeader('Cookie'), 'Cookie sent');
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(create.getBody());
        Assert.areEqual('Test Opp', body.get('name'), 'name');
        Assert.areEqual('Doe Company', body.get('client_name'), 'client_name');
        Assert.areEqual('006000000000001AAA', body.get('contract_id'), 'contract_id');
        Assert.areEqual('', body.get('contact_email'), 'Empty contact_email');
        Assert.areEqual('', body.get('contract_number'), 'Empty contract_number');
        Assert.areEqual('sarah@example.com', body.get('owner_email'), 'owner_email');
        Assert.isFalse(body.containsKey('category_ids'), 'category_ids not sent');
        Assert.areEqual(false, ((Map<String, Object>) body.get('locks')).get('delete'), 'Locks all false');
    }

    @IsTest
    static void broadsignError() {
        BroadsignMock mock = new BroadsignMock();
        mock.createStatus = 400;
        mock.createBody = '{"message": "bad request"}';
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        List<BSD_SendProposalAction.Result> results = BSD_SendProposalAction.send(new List<BSD_SendProposalAction.Request>{ sample() });
        Test.stopTest();

        Assert.isNull(results[0].proposalId, 'No id');
        Assert.areEqual(400, results[0].statusCode, 'Status returned');
        Assert.isTrue(results[0].errorMessage.contains('400'), 'Error with status');
    }

    @IsTest
    static void loginFailsAndEdgeCases() {
        BroadsignMock mock = new BroadsignMock();
        mock.loginStatus = 401;
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        List<BSD_SendProposalAction.Result> results = BSD_SendProposalAction.send(new List<BSD_SendProposalAction.Request>{ sample(), null });
        Test.stopTest();

        Assert.isTrue(results[0].errorMessage.startsWith('Broadsign Direct login failed'), 'Login error');
        Assert.isNotNull(results[1].errorMessage, 'Null request handled');
        Assert.isTrue(mock.creates.isEmpty(), 'No create without login');
        Assert.isTrue(BSD_SendProposalAction.send(null).isEmpty(), 'No requests');
        Assert.isNull(BSD_SendProposalAction.readProposalId(''), 'Blank body');
        Assert.isNull(BSD_SendProposalAction.readProposalId('not json'), 'Not JSON');
        Assert.areEqual(7, BSD_SendProposalAction.readProposalId('{"id": 7}'), 'Id read');
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(BSD_SendProposalAction.buildBody(new BSD_SendProposalAction.Request()));
        Assert.areEqual(0, body.get('price'), 'Blank price sent as 0');
        Assert.areEqual('', body.get('description'), 'Blank description sent as empty');
    }
}
