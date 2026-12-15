import { LightningElement, api } from 'lwc';
import submitFeedback from '@salesforce/apex/RegistrationDashboardController.submitFeedback';

const RATINGS = [1, 2, 3, 4, 5];

/** Feedback form of one registration. Shows the rating instead of the form once feedback has been given. */
export default class RegistrationFeedback extends LightningElement {
    @api registrationId;
    @api eventName;
    /** True when feedback was given earlier. */
    @api alreadyGiven = false;
    /** Rating given earlier. */
    @api givenRating;

    rating = 0;
    comments = '';
    isSubmitting = false;
    isSaved = false;
    errorMessage = '';

    get isSubmitted() {
        return this.isSaved || this.alreadyGiven;
    }

    get shownRating() {
        return this.isSaved ? this.rating : this.givenRating;
    }

    get stars() {
        return RATINGS.map((value) => ({
            value,
            key: `star-${value}`,
            cssClass: `rd-star ${value <= this.rating ? 'rd-star-filled' : ''}`
        }));
    }

    handleStarClick(event) {
        this.rating = parseInt(event.currentTarget.dataset.rating, 10);
        this.errorMessage = '';
    }

    handleCommentsInput(event) {
        this.comments = event.target.value;
    }

    async handleSubmit() {
        if (!this.rating) {
            this.errorMessage = 'Please select a star rating first.';
            return;
        }
        this.isSubmitting = true;
        this.errorMessage = '';
        try {
            await submitFeedback({
                registrationId: this.registrationId,
                rating: this.rating,
                comments: this.comments
            });
            this.isSaved = true;
        } catch (error) {
            this.errorMessage = error?.body?.message || 'Could not submit feedback.';
        } finally {
            this.isSubmitting = false;
        }
    }
}
