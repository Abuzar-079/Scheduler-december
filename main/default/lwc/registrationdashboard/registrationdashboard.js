import { LightningElement, api, track } from 'lwc';
import getDashboard from '@salesforce/apex/RegistrationDashboardController.getDashboard';
import submitFeedback from '@salesforce/apex/RegistrationDashboardController.submitFeedback';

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
            })),
            showSurvey: !reg.feedbackSubmitted,
            draftRating: 0,
            stars: this.buildStars(0),
            isSubmittingFeedback: false,
            surveyError: ''
        }));
        return { ...result, registrations };
    }

    buildStars(rating) {
        return [1, 2, 3, 4, 5].map((v) => ({
            value: v,
            key: `star-${v}`,
            cssClass: `rd-star ${v <= rating ? 'rd-star-filled' : ''}`
        }));
    }

    updateRegistration(regId, changes) {
        this.dashboard = {
            ...this.dashboard,
            registrations: this.dashboard.registrations.map((r) =>
                r.registrationId === regId ? { ...r, ...changes } : r
            )
        };
    }

    handleStarClick(event) {
        const regId = event.currentTarget.dataset.regid;
        const rating = parseInt(event.currentTarget.dataset.rating, 10);
        this.updateRegistration(regId, {
            draftRating: rating,
            stars: this.buildStars(rating),
            surveyError: ''
        });
    }

    async handleSubmitFeedback(event) {
        const regId = event.currentTarget.dataset.regid;
        const reg = this.dashboard.registrations.find((r) => r.registrationId === regId);
        if (!reg) return;

        if (!reg.draftRating) {
            this.updateRegistration(regId, { surveyError: 'Please select a star rating first.' });
            return;
        }

        const textarea = this.template.querySelector(`textarea[data-regid="${regId}"]`);
        const comments = textarea ? textarea.value : '';

        this.updateRegistration(regId, { isSubmittingFeedback: true, surveyError: '' });
        try {
            await submitFeedback({
                registrationId: regId,
                eventId: reg.eventId,
                rating: reg.draftRating,
                comments
            });
            this.updateRegistration(regId, {
                feedbackSubmitted: true,
                showSurvey: false,
                existingRating: reg.draftRating,
                existingComments: comments,
                isSubmittingFeedback: false
            });
        } catch (e) {
            this.updateRegistration(regId, {
                isSubmittingFeedback: false,
                surveyError: (e && e.body && e.body.message) || 'Could not submit feedback.'
            });
        }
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