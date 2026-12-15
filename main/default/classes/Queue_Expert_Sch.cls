/**
 * @description Server side of the Queue Expert screen, where a staff member works through their queue: it loads the
 *              queue and the details of a registration, starts and finishes serving, cancels, and saves the details
 *              form. The work is done by QueueExpertSchSupport and QueueExpertRecordActionSupport.
 */
public with sharing class Queue_Expert_Sch {

    /**
     * @description Opens the screen for the current user.
     * @return Checked-in appointments of today (or today's appointments when nobody is checked in), categories, field
     *         sets and the user's name. errmsg is set when the screen cannot be loaded.
     */
    @AuraEnabled
    public static QueueExpertWrapper initSetUp() {
        try {
            return QueueExpertSchSupport.loadInitial();
        } catch (Exception e) {
            QueueExpertWrapper result = new QueueExpertWrapper();
            result.errmsg = 'Unable to initialize queue expert data.';
            return result;
        }
    }

    /**
     * @description Loads the queue for the filters chosen on the screen.
     * @param request Location, staff member, service and appointment category.
     * @return Queue, and the registration being served with its notes and files.
     */
    @AuraEnabled
    public static QueueExpertWrapper getRecordsOfLocationsonLoad(QueueExpertLocationLoadRequest request) {
        try {
            return QueueExpertSchSupport.loadQueue(request == null ? new QueueExpertLocationLoadRequest() : request);
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Loads a registration for the detail panel.
     * @param id Id of the registration.
     * @return The registration with its notes, files, owner and record type.
     */
    @AuraEnabled
    public static QueueExpertWrapper getRegDetails(String id) {
        try {
            return QueueExpertSchSupport.loadDetails(QueueExpertAccessSupport.toRegistrationId(id));
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Starts serving a customer.
     * @param id Id of the registration.
     * @param waitingTime Wait shown on the screen, such as 0h 30m 0s.
     * @return The registration with its notes, files, owner and record type.
     */
    @AuraEnabled
    public static QueueExpertWrapper popUpRecordsOfId(String id, String waitingTime) {
        try {
            Id registrationId = QueueExpertAccessSupport.toRegistrationId(id);
            QueueExpertAccessSupport.assertCanEdit();
            QueueExpertRecordActionSupport.startServing(registrationId, waitingTime);
            return QueueExpertSchSupport.loadDetails(registrationId);
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Finishes or cancels a registration.
     * @param passedId Id of the registration.
     * @param status New status, such as Completed or Cancelled.
     * @param purpose Reason given when cancelling, or blank.
     * @return An empty result; a failure is raised as an error.
     */
    @AuraEnabled
    public static QueueExpertWrapper setStatus(String passedId, String status, String purpose) {
        try {
            Id registrationId = QueueExpertAccessSupport.toRegistrationId(passedId);
            QueueExpertAccessSupport.assertCanEdit();
            QueueExpertRecordActionSupport.finish(registrationId, status, purpose);
            return new QueueExpertWrapper();
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Saves the details form of a registration and marks it as Completed.
     * @param regId Id of the registration.
     * @param recValues JSON list of the form values, in the order of the screen's form.
     * @return An empty result; a failure is raised as an error.
     */
    @AuraEnabled
    public static QueueExpertWrapper updateRecordValues(String regId, String recValues) {
        try {
            Id registrationId = QueueExpertAccessSupport.toRegistrationId(regId);
            QueueExpertAccessSupport.assertCanEdit();
            QueueExpertRecordActionSupport.saveDetails(registrationId, QueueExpertAccessSupport.toFormValues(recValues));
            return new QueueExpertWrapper();
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    private static AuraHandledException toAuraError(Exception cause) {
        AuraHandledException error = new AuraHandledException(cause.getMessage());
        error.setMessage(cause.getMessage());
        return error;
    }
}
