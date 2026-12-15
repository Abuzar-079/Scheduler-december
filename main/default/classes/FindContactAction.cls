/**
 * @description Agent action that finds a contact and linked family members.
 * It is global because Agentforce runs an Apex action of a managed package only when its class,
 * method and variables are global ("Design Managed Apex for Agentforce"). The work is done in public classes.
 */
global with sharing class FindContactAction {
    /**
     * @description Search criteria.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class ContactSearchRequest {
        @InvocableVariable(required=false description='The attendee\'s full name, if provided.')
        global String name;
        @InvocableVariable(required=false description='The attendee\'s email address, if provided.')
        global String email;
        @InvocableVariable(required=false description='The attendee\'s phone number, if provided.')
        global String phone;
    }
    /**
     * @description One contact that matches the criteria.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class ContactMatch {
        @InvocableVariable global String contactId;
        @InvocableVariable global String name;
        @InvocableVariable global String email;
        @InvocableVariable global String phone;
        @InvocableVariable global String relationship;
    }
    /**
     * @description Outcome of the search.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class ContactSearchResult {
        @InvocableVariable global List<ContactMatch> matches;
        @InvocableVariable global Boolean hasError;
        @InvocableVariable global String errorMessage;
    }

    /**
     * @description Searches contacts by name, email or phone and adds linked family members.
     * @param requests Requests passed in by the agent or flow.
     * @return One result per request.
     */
    @InvocableMethod(label='Find Contact' description='Searches for an existing contact by name, email, or phone (any combination), and returns them along with any linked family members who could also be registered.')
    global static List<ContactSearchResult> findContact(List<ContactSearchRequest> requests) {
        ContactSearchResult result;
        try {
            result = AgentLookupService.findContact(requests[0]);
        } catch (Exception e) {
            result = new ContactSearchResult();
            result.matches = new List<ContactMatch>();
            result.hasError = true;
            result.errorMessage = 'Unable to look up contact right now.';
        }
        return new List<ContactSearchResult>{ result };
    }
}
