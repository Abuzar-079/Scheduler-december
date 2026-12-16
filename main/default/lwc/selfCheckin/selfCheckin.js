import { LightningElement, track } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { wire } from 'lwc';
import validateCheckinToken from '@salesforce/apex/RegistrationDashboardController.validateCheckinToken';
import processCheckin       from '@salesforce/apex/RegistrationDashboardController.processCheckin';

const CHECKIN_FAILED = { success: false, message: 'Check-in failed. Please try again.' };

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
        // Lightning pages only pass on parameters with a prefix; sites also pass on the plain name.
        this.token = ref.state?.c__token || ref.state?.token || '';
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
        const result = (await processCheckin({ token: this.token, email: this.email }).catch(() => null)) || CHECKIN_FAILED;
        this.message      = result.message;
        this.step         = result.success ? 'success' : 'error';
        this.isSubmitting = false;
    }

    retryEmail() { this.step = 'email'; this.message = ''; }

    get isLoading()  { return this.step === 'loading'; }
    get isInvalid()  { return this.step === 'invalid'; }
    get isEmail()    { return this.step === 'email'; }
    get isSuccess()  { return this.step === 'success'; }
    get isError()    { return this.step === 'error'; }
}