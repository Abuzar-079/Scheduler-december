import { LightningElement, api, track } from 'lwc';
import getDashboard from '@salesforce/apex/RegistrationDashboardController.getDashboard';

export default class RegistrationDashboard extends LightningElement {
    @api email;            // preferred: pulls every registration for this person
    @api registrationId;   // fallback: single registration lookup

    @track dashboard;
    isLoading = true;
    errorMessage = '';
    hasLoaded = false;

    connectedCallback() {
        this.loadDashboard();
    }

    async loadDashboard() {
        this.isLoading = true;
        this.errorMessage = '';
        try {
            const result = await getDashboard({
                email: this.email,
                registrationId: this.registrationId
            });
            this.dashboard = this.decorate(result);
        } catch (e) {
            this.errorMessage = (e && e.body && e.body.message) || 'Could not load your dashboard.';
        } finally {
            this.isLoading = false;
            this.hasLoaded = true;
        }
    }

    decorate(result) {
        if (!result) return result;
        const registrations = (result.registrations || []).map((reg) => ({
            ...reg,
            progressStyle: `width: ${reg.attendancePct}%`,
            badges: (reg.badges || []).map((b) => ({
                ...b,
                cssClass: `rd-badge rd-badge-${b.variant}`
            }))
        }));
        return { ...result, registrations };
    }

    get hasData() {
        return !this.isLoading &&
            this.dashboard &&
            this.dashboard.registrations &&
            this.dashboard.registrations.length > 0;
    }

    get hasError() {
        return !this.isLoading && !!this.errorMessage;
    }

    get hasEmptyState() {
        return this.hasLoaded &&
            !this.errorMessage &&
            (!this.dashboard || !this.dashboard.registrations || this.dashboard.registrations.length === 0);
    }
}