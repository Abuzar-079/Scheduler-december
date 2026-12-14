import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import fetchCredential from '@salesforce/apex/CredentialsSetupController_Sch.fetchCredential';
import saveCredential from '@salesforce/apex/CredentialsSetupController_Sch.saveCredential';
import editCredEncrp from '@salesforce/apex/CredentialsSetupController_Sch.editCredEncrp';
import deleteCred from '@salesforce/apex/CredentialsSetupController_Sch.deleteCred';

export default class CredentialsSetupLWCSch extends LightningElement {
    @api errorMsg = '';
    @api flows = 'tabs';
    @api allCredentials = [];
    @api credToDel = '';
    @api currentStatus = '';
    @api Spinner = false;
    @api cred2Upsert = { sobjectType: 'CredentialsSCH__c', Name: '' };
    showDelModal = false;

    // Payment is the only supported type for this component.
    creType = 'Payment';

    connectedCallback() {
        console.log('[connectedCallback] component initializing...');
        this.initial();
    }

    @api
    closeError() {
        this.errorMsg = '';
    }

    @api
    initial() {
        console.log('[initial] Fetching payment credentials...');
        this.Spinner = true;
        fetchCredential()
            .then((res) => {
                this.errorMsg = res?.errorMsg || '';
                this.allCredentials = res?.allCredentials || [];
                console.log('[initial] allCredentials set:', this.allCredentials.length);
                this.Spinner = false;
            })
            .catch((err) => {
                console.error('[initial] Apex error:', err);
                this.Spinner = false;
                this.errorMsg = this.formatApexError(err);
            });
    }

    @api
    delcloseModal() {
        this.showDelModal = false;
    }

    @api
    delOpenModal(event) {
        const credToDel = event?.target?.name || event?.detail?.name || event?.currentTarget?.dataset?.name;
        console.log('[delOpenModal] Opening modal for:', credToDel);
        this.credToDel = credToDel;
        this.showDelModal = true;
    }

    @api
    newCredential() {
        console.log('[newCredential] Starting new credential flow');
        this.currentStatus = 'New';
        this.flows = 'upsertCredential';
        this.cred2Upsert = { sobjectType: 'CredentialsSCH__c' };
    }

    @api
    ShowTabs() {
        console.log('[ShowTabs] Returning to list view');
        this.flows = 'tabs';
        this.cred2Upsert = {};
        this.initial();
    }

    @api
    resetForm() {
        const c = { ...(this.cred2Upsert || {}) };
        Object.keys(c).forEach((k) => (c[k] = ''));
        c.Active__c = false;
        this.cred2Upsert = c;
    }

    @api
    saveCredential1() {
        console.log('[saveCredential1] Starting save');
        this.Spinner = true;
        const cred = { ...(this.cred2Upsert || {}) };
        cred.Type__c = this.creType;
        console.log('[saveCredential1] Payload before validation:', JSON.stringify(cred));

        if (cred.Username_Login__c && cred.Username_Login__c.length >= 150) {
            this.showToast('Error!', 'User Name is too long, max size is 150', 'error');
            this.Spinner = false;
            return;
        }
        if (!cred.Name || cred.Name.trim() === '') {
            this.showToast('Error!', 'Name Missing', 'error');
            this.Spinner = false;
            return;
        }
        if (!cred.URL__c) {
            this.showToast('Error!', 'Enter the URL', 'error');
            this.Spinner = false;
            return;
        }
        const urlPattern = /^(https?:\/\/)?([a-z0-9-]+\.)+[a-z]{2,6}(\/[^\s]*)?$/i;
        if (!urlPattern.test(cred.URL__c)) {
            this.showToast('Error!', 'Please enter a valid URL', 'error');
            this.Spinner = false;
            return;
        }
        if (cred.Priority__c) {
            const regex = /^\d+$/;
            if (!regex.test(cred.Priority__c)) {
                this.showToast('Error!', 'Please enter a Number for priority', 'error');
                this.Spinner = false;
                return;
            }
        }

        console.log('[saveCredential1] Validations passed, calling Apex...');
        saveCredential({ credential2Insert: JSON.stringify(cred) })
            .then((res) => {
                console.log('[saveCredential1] saveCredential result:', JSON.stringify(res));
                this.errorMsg = res?.errorMsg || '';
                if (this.errorMsg.includes('There is already an item in this list with the name')) {
                    this.errorMsg = 'There is already an item that exists with this name';
                }
                if (!this.errorMsg) {
                    console.log('[saveCredential1] Save successful, refreshing list');
                    this.flows = 'tabs';
                    this.cred2Upsert = {};
                    this.initial();
                }
                this.Spinner = false;
            })
            .catch((err) => {
                console.error('[saveCredential1] Apex error:', err);
                this.Spinner = false;
                this.errorMsg = this.formatApexError(err);
            });
    }

    @api
    editPayCred(event) {
        try {
            console.log('[editPayCred] Called');
            const credToEdit = event?.target?.name;
            this.currentStatus = 'Edit';
            this.Spinner = true;
            editCredEncrp({ credentialId: credToEdit })
                .then((res) => {
                    console.log('[editPayCred] Response:', JSON.stringify(res));
                    this.cred2Upsert = res?.editCredentials || {};
                    this.Spinner = false;
                })
                .catch((err) => {
                    console.error('[editPayCred] Error:', err);
                    this.errorMsg = this.formatApexError(err);
                    this.Spinner = false;
                });
            this.flows = 'upsertCredential';
        } catch (error) {
            console.error('[editPayCred] JS Error:', error);
        }
    }

    @api
    deleteDocusign() {
        console.log('[deleteDocusign] Deleting credential:', this.credToDel);
        this.Spinner = true;
        deleteCred({ credId2Del: this.credToDel })
            .then((res) => {
                console.log('[deleteDocusign] deleteCred result:', JSON.stringify(res));
                this.errorMsg = res?.errorMsg || '';
                this.Spinner = false;
                if (!this.errorMsg) {
                    console.log('[deleteDocusign] Success, refreshing and closing modal');
                    this.credToDel = '';
                    this.showToast('Success!', 'Credential deleted successfully.', 'success');
                    this.delcloseModal();
                }
            })
            .catch((err) => {
                console.error('[deleteDocusign] Apex error:', err);
                this.Spinner = false;
                this.errorMsg = this.formatApexError(err);
            })
            .finally(() => {
                this.initial();
            });
    }

    onFieldChange = (event) => {
        const field = event.target.name || event.target.dataset.field;
        if (!field) {
            console.warn('[onFieldChange] Missing name/data-field on input', event.target);
            return;
        }
        const isCheckbox = event.target.type === 'checkbox';
        const value = isCheckbox ? event.target.checked : event.target.value;

        const c = { ...(this.cred2Upsert || {}) };
        c[field] = value;
        this.cred2Upsert = c;

        console.log('[onFieldChange]', field, '=', value);
    };

    // -------- utility --------
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    formatApexError(err) {
        let msg = 'Unexpected error';
        if (err && err.body) {
            if (Array.isArray(err.body)) msg = err.body.map((e) => e.message).join(' ');
            else if (typeof err.body.message === 'string') msg = err.body.message;
            if (err.body.stackTrace) msg += ' ' + err.body.stackTrace;
        } else if (err && err.message) msg = err.message;
        return msg;
    }

    // -------- template getters --------
    get hasError() {
        return this.errorMsg && this.errorMsg.trim() !== '';
    }
    get isTabs() {
        return this.flows === 'tabs';
    }
    get isUpsertCredential() {
        return this.flows === 'upsertCredential';
    }
}