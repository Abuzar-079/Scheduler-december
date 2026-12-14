import { LightningElement, track } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { wire } from 'lwc';
import validateCheckinToken from '@salesforce/apex/RegistrationDashboardController.validateCheckinToken';
import processCheckin       from '@salesforce/apex/RegistrationDashboardController.processCheckin';

export default class SelfCheckin extends LightningElement {
    @track step        = 'loading'; // loading | invalid | email | success | error
    @track eventName   = '';
    @track email       = '';
    @track message     = '';
    @track isSubmitting = false;
    token = '';

    @wire(CurrentPageReference)
    async handlePageRef(ref) {
        if (!ref) return;
        this.token = ref.state?.token || '';
        if (!this.token) { this.step = 'invalid'; this.message = 'No check-in token found.'; return; }

        try {
            const result = await validateCheckinToken({ token: this.token });
            if (result.valid) {
                this.eventName = result.eventName;
                this.step      = 'email';
            } else {
                this.step    = 'invalid';
                this.message = result.reason || 'Invalid QR code.';
            }
        } catch (e) {
            this.step    = 'invalid';
            //this.message = 'Could not validate check-in link.';
            this.message = 'Could not validate: ' + (e.body?.message || e.message || JSON.stringify(e));
        }
    }

    handleEmailChange(event) { this.email = event.target.value; }

    async handleSubmit() {
        if (!this.email) return;
        this.isSubmitting = true;
        try {
            const result = await processCheckin({ token: this.token, email: this.email });
            if (result.success) {
                this.message = result.message;
                this.step    = 'success';
            } else {
                this.message = result.message;
                this.step    = 'error';
            }
        } catch (e) {
            this.message = 'Check-in failed. Please try again.';
            this.step    = 'error';
        } finally {
            this.isSubmitting = false;
        }
    }

    retryEmail() { this.step = 'email'; this.message = ''; }

    get isLoading()  { return this.step === 'loading'; }
    get isInvalid()  { return this.step === 'invalid'; }
    get isEmail()    { return this.step === 'email'; }
    get isSuccess()  { return this.step === 'success'; }
    get isError()    { return this.step === 'error'; }
}