// global is required: subscriber orgs add these invocable actions to their own Agentforce agents and flows. Code-style metrics are accepted. No security rule is suppressed.
/**
 * @description Agent action that finds a contact and linked family members.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier,PMD.CyclomaticComplexity,PMD.NcssCount')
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
        ContactSearchResult result = new ContactSearchResult();
        result.matches = new List<ContactMatch>();
        result.hasError = false;

        try {
            ContactSearchRequest req = requests[0];
            String nameFilter = String.isNotBlank(req.name) ? req.name : null;
            String emailFilter = String.isNotBlank(req.email) ? req.email : null;
            String phoneFilter = String.isNotBlank(req.phone) ? req.phone : null;

            List<String> conditions = new List<String>();
            Map<String, Object> binds = new Map<String, Object>();

            if (emailFilter != null) {
                conditions.add('Email = :emailFilter');
                binds.put('emailFilter', emailFilter);
            }
            if (phoneFilter != null) {
                conditions.add('(Phone = :phoneFilter OR MobilePhone = :phoneFilter)');
                binds.put('phoneFilter', phoneFilter);
            }
            if (nameFilter != null) {
                conditions.add('Name LIKE :nameLike');
                binds.put('nameLike', '%' + String.escapeSingleQuotes(nameFilter) + '%');
            }

            if (conditions.isEmpty()) {
                return new List<ContactSearchResult>{ result }; // nothing to search on
                    }

            String query = 'SELECT Id, Name, Email, Phone, MobilePhone FROM Contact WHERE ('
                + String.join(conditions, ' OR ') + ') LIMIT 20';

            List<Contact> found = Database.queryWithBinds(query, binds, AccessLevel.USER_MODE);

            if (found.isEmpty()) {
                return new List<ContactSearchResult>{ result };
            }

            Id primaryId = found[0].Id;
            List<EventBooking_Sch.RecordWrp> family = EventBooking_Sch.getParentAndChildContacts(primaryId);

            for (EventBooking_Sch.RecordWrp w : family) {
                ContactMatch m = new ContactMatch();
                m.contactId = w.Id;
                m.name = w.Name;
                m.email = w.Email;
                m.phone = w.Phone;
                m.relationship = w.Family;
                result.matches.add(m);
            }
        } catch (Exception e) {
            result.hasError = true;
            result.errorMessage = 'Unable to look up contact right now.';
        }

        return new List<ContactSearchResult>{ result };
    }
}
