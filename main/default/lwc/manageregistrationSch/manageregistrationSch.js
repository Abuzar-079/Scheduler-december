import { LightningElement, track, api } from 'lwc';
import { saveRecord } from 'c/schedulerUtilsSch';
import getRegistration from '@salesforce/apex/SelfCheckInAndCheckOut.getRegistration';
import getCancellationReasons from '@salesforce/apex/SelfCheckInAndCheckOut.getCancellationReasons';
import getSiblingRegistrations from '@salesforce/apex/SelfCheckInAndCheckOut.getSiblingRegistrations';
import cancelRegistrations from '@salesforce/apex/SelfCheckInAndCheckOut.cancelRegistrations';

export default class ManageregistrationSch extends LightningElement {
    @api rId;
    @api recordId;

    @track createReg = {
        sobjectType: 'Registration_SCH__c',
        Id: '',
        Name: '',
        Customer_Name__c: '',
        Customer_Lastname__c: '',
        Customer_Email__c: '',
        Customer_Contact__c: '',
        Purpose__c: '',
        Status__c: '',
        Registration_Time__c: '',
        End_Time__c: '',
        Registration_SCH__c: '',
        Registration_SCH__r: {},
        Event__r: {}
    };

    @track cancellationReasons = [];
    @track cancellationReason = '';
    @track reasonMissing = false;

    @track showCancelModal = false;
    @track showSiblingModal = false;
    @track showFinalConfirm = false;
    @track siblingRegs = [];

    @track showMainSpin = false;
    @track showBookingWarning = false;
    @track saveErrorMsg = '';
    @track toastMessage = '';

    connectedCallback() {
        this.loadRegistration();
    }

    loadRegistration() {
        this.showMainSpin = true;
        getRegistration({ regId: this.rId || this.recordId })
            .then(result => {
                this.createReg = result;
            })
            .catch(error => {
                console.error('Error fetching registration:', error);
                this.saveErrorMsg = 'Could not load this registration.';
                this.showBookingWarning = true;
            })
            .finally(() => {
                this.showMainSpin = false;
            });
    }

    fetchCancellationReasons() {
        return getCancellationReasons()
            .then(result => {
                this.cancellationReasons = result.map(option => ({
                    label: option.label,
                    value: option.value
                }));
            })
            .catch(error => {
                console.error('Error fetching cancellation reasons:', error);
            });
    }

    // ---------- Derived state ----------

    /*get isPastRegistration() {
        if (this.createReg?.Registration_Time__c) {
            const regDate = new Date(this.createReg.Registration_Time__c);
            const now = new Date();
            return regDate <= now;
        }
        return false;
    }*/
    get isPastRegistration() {
    // Lock only once the event has actually ended — use End_Time__c
    // if present so a series that started in the past but runs into
    // the future isn't treated as over.
    const relevantDate = this.createReg?.End_Time__c || this.createReg?.Registration_Time__c;
    if (relevantDate) {
        return new Date(relevantDate) <= new Date();
    }
    return false;
}

    get isCancelled() {
        return this.createReg?.Status__c === 'Cancelled';
    }

    get isLocked() {
        return this.isPastRegistration || this.isCancelled;
    }

    get showLockedBanner() {
        return this.isLocked;
    }

    get lockedMessage() {
        if (this.isCancelled) {
            return 'This registration has already been cancelled. No further changes can be made.';
        }
        if (this.isPastRegistration) {
            return 'This registration date has passed. It can no longer be edited or cancelled.';
        }
        return '';
    }

    get hasParentRegistration() {
        return !!this.createReg?.Registration_SCH__c;
    }

    get hasSelectedSiblings() {
        return this.siblingRegs.some(sib => sib.selected);
    }

    get selectedSiblingLabels() {
        return this.siblingRegs.filter(sib => sib.selected).map(sib => sib.displayLabel);
    }

    // ---------- Field editing ----------

    handleInputChange(event) {
        const field = event.target.dataset.id;
        this.createReg[`${field}__c`] = event.target.value;
    }

    async handleUpdate() {
        try {
            this.showMainSpin = true;
            const { Id, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c, Purpose__c } = this.createReg;
            await saveRecord('Registration_SCH__c', {
                Id, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c, Purpose__c
            });
            this.toastMessage = 'Registration updated successfully.';
        } catch (error) {
            console.error('Error updating registration:', error);
            this.saveErrorMsg = 'There was a problem updating this registration.';
            this.showBookingWarning = true;
        } finally {
            this.showMainSpin = false;
        }
    }

    handleBack() {
        window.location.assign('/' + this.createReg.Id);
    }

    closeToast() {
        this.toastMessage = '';
    }

    // ---------- Cancellation flow ----------
    // Step 1: pick a reason
    // Step 2: if other registrations share the same parent, offer to cancel them too
    // Step 3: final confirmation before committing

    handleCancelClick() {
       if (this.cancelDisabled) {
        return;
    }
        this.cancellationReason = '';
        this.reasonMissing = false;
        this.showCancelModal = true;
        if (this.cancellationReasons.length === 0) {
            this.fetchCancellationReasons();
        }
    }

    handleCloseModal() {
        this.showCancelModal = false;
        this.cancellationReason = '';
        this.reasonMissing = false;
    }

    handleCancellationReasonChange(event) {
        this.cancellationReason = event.detail.value;
        this.reasonMissing = false;
    }

    async handleReasonContinue() {
        if (!this.cancellationReason) {
            this.reasonMissing = true;
            return;
        }
        this.showCancelModal = false;

        try {
            this.showMainSpin = true;
            const siblings = this.createReg.Registration_SCH__c
                ? await getSiblingRegistrations({
                      parentId: this.createReg.Registration_SCH__c,
                      excludeId: this.createReg.Id
                  })
                : [];

            if (siblings && siblings.length > 0) {
                this.siblingRegs = siblings.map(sib => ({
                    Id: sib.Id,
                    selected: false,
                    displayLabel: `${sib.Name} — ${sib.Customer_Name__c || ''} ${sib.Customer_Lastname__c || ''}`.trim()
                }));
                this.showSiblingModal = true;
            } else {
                this.siblingRegs = [];
                this.showFinalConfirm = true;
            }
        } catch (error) {
            console.error('Error checking related registrations:', error);
            // Fall back to a plain confirmation if the sibling lookup fails
            this.siblingRegs = [];
            this.showFinalConfirm = true;
        } finally {
            this.showMainSpin = false;
        }
    }

    handleSiblingToggle(event) {
        const id = event.target.dataset.id;
        const checked = event.target.checked;
        this.siblingRegs = this.siblingRegs.map(sib =>
            sib.Id === id ? { ...sib, selected: checked } : sib
        );
    }

    handleSiblingBack() {
        this.showSiblingModal = false;
        this.showCancelModal = true;
    }

    handleSiblingContinue() {
        this.showSiblingModal = false;
        this.showFinalConfirm = true;
    }

    handleFinalCancelBack() {
        this.showFinalConfirm = false;
        if (this.siblingRegs.length > 0) {
            this.showSiblingModal = true;
        } else {
            this.showCancelModal = true;
        }
    }

    async handleConfirmCancel() {
        try {
            this.showMainSpin = true;
            const idsToCancel = [this.createReg.Id, ...this.siblingRegs.filter(s => s.selected).map(s => s.Id)];

            await cancelRegistrations({ regIds: idsToCancel, reason: this.cancellationReason });

            this.createReg.Status__c = 'Cancelled';
            this.toastMessage = idsToCancel.length > 1
                ? 'Registration and related registrations cancelled successfully.'
                : 'Registration cancelled successfully.';

            this.showFinalConfirm = false;
            this.showSiblingModal = false;
            this.showCancelModal = false;
            this.cancellationReason = '';
            this.siblingRegs = [];
        } catch (error) {
            console.error('Error cancelling registration:', error);
            this.saveErrorMsg = 'There was a problem cancelling this registration.';
            this.showBookingWarning = true;
            this.showFinalConfirm = false;
        } finally {
            this.showMainSpin = false;
        }
    }
    get hasEntryFee() {
    return !!(this.createReg?.Event__r?.Entry_Fee__c && this.createReg.Event__r.Entry_Fee__c > 0);
}

get cancelDisabled() {
    return this.isLocked || this.hasEntryFee;
}

get showRefundNotice() {
    return this.hasEntryFee && !this.isLocked;
}
}