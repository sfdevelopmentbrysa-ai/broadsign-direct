/**
 * The aura Controller for syncing a proposal based on an Opportunity.
 * @param {Aura.Component} component - The aura component.
 * @param {Aura.Event} event - The aura event.
 * @param {Aura.Helper} helper - The aura helper.
 */
({
    doInit: function(component, event, helper) {
        // Create an action to call the syncProposalOfOpp method in the controller
        var action = component.get("c.syncProposalOfOpp");
        action.setParams({
            "opportunityId":component.get("v.recordId")
        });
        action.setCallback(this, function(response) {
            // Get the state of the response
            var state = response.getState();
            
            // If the state is SUCCESS, show a success toast and navigate to the record
            if (state === "SUCCESS") 
            {
                var result = response.getReturnValue();
                
                // Create toast parameters for the success toast
                let toastParams = {title: "Info",message: 'Broadsign Direct Proposal sync for this Opportunity is'+result,type: "info"};
                
                let toastEvent = $A.get("e.force:showToast");
                toastEvent.setParams(toastParams);
                toastEvent.fire();
                
                // Create a navigateToSObject event and set the recordId parameter
                var navEvt = $A.get("e.force:navigateToSObject");
                navEvt.setParams({
                    "recordId": component.get("v.recordId")
                });
                navEvt.fire();
            }
            else 
            {
                console.log("Failed with state: " + state);
                
                var errors = response.getError();  
                var errorMsg = errors[0].message;
                
                console.log('error----'+errors[0].message);
                
                let toastParams = { mode: 'sticky', title: "Error", message: errorMsg, type: "error" };
                // Create a toast event and set the parameters
                let toastEvent = $A.get("e.force:showToast");
                toastEvent.setParams(toastParams);
                toastEvent.fire();
            }
        });
        // Enqueue the action
        $A.enqueueAction(action);
    }  
})