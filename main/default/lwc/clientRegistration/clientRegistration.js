import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAllInitDetails from '@salesforce/apex/ClientRegistration.getAllInitDetails';
//import getAllContactDetailsEO from '@salesforce/apex/ClientRegistration.getAllContactDetailsEO';
import getAllContactDetailsEO from '@salesforce/apex/ClientRegistration.getContactDetailsEO';
//import getSearchRecordEO from '@salesforce/apex/ClientRegistration.getSearchRecordEO';
import getSearchRecordEO from '@salesforce/apex/ClientRegistration.getSearchRecord';
//import SaveRecordsEO from '@salesforce/apex/ClientRegistration.SaveRecordsEO';
import SaveRecordsEO from '@salesforce/apex/ClientRegistration.SaveContactsEO';
//import createFamilyId from '@salesforce/apex/ClientRegistration.createFamilyId';
import getConsentSettings from '@salesforce/apex/ClientRegistration.getConsentSettings';

// Default empty client shape
const emptyClient = () => ({
    isOrganization: false,
    Account: {},
    Contact: {
        FirstName: '',
        LastName: '',
        Phone: '',
        Email: '',
        MobilePhone: '',
        Relationship__c: '',
        Is_Adult__c: false
    },
   
    isNew: true,
    Day: '',
    Month: '',
    Year: '',
    hasSignedConsent: false
});

let childKeyCounter = 0;
const emptyChildWrapper = () => ({
    key: `child-${++childKeyCounter}-${Date.now()}`,
    data: emptyClient(),
    searchString: '',
    showSearchPanel: false,
    contactId: ''
});

// Builds initials from a full name string, e.g. "Jane Doe" -> "JD"
const initialsFromName = (name) => {
    if (!name) return '?';
    const parts = name.trim().split(/\s+/);
    const first = parts[0] ? parts[0][0] : '';
    const last = parts.length > 1 ? parts[parts.length - 1][0] : '';
    return (first + last).toUpperCase() || '?';
};

const initialsFromFirstLast = (first, last) => {
    const f = first ? first[0] : '';
    const l = last ? last[0] : '';
    return (f + l).toUpperCase() || '?';
};

export default class ClientRegistration extends LightningElement {
    @track parentClient = emptyClient();
    @track childClients = [];

    parentContactId = '';
    parentMemberId = '';
    conRelId = '';

    pSearchString = '';
    @track searchResults = [];
    pShowSearchPanel = false;

    @track relationshipOptions = [];
    @track dayOptions = [];
    @track monthOptions = [];
    @track yearOptions = [];

    isLoading = false;
    exceptionError = '';

    // Family members linked to the currently-selected parent via a shared
    // ConRel.Family__c, surfaced after a search selection so they can be
    // reviewed or pulled into an editable child card.
    @track parentFamilyMembers = [];
    requireConsent = false;
consentMessage = '';
consentAccepted = false;

    connectedCallback() {
        this.loadInitDetails();
         this.loadConsentSettings();
    }
    loadConsentSettings() {
    getConsentSettings()
        .then((result) => {
            this.requireConsent = !!result.requireConsent;
            this.consentMessage = result.consentMessage || '';
        })
        .catch((error) => this.handleError(error));
}

get needsConsent() {
    if (!this.requireConsent) return false;
    const parentNeeds = !this.parentClient.hasSignedConsent;
    const childNeeds = this.childClients.some(
        (c) => c.data.Contact.Is_Adult__c === true && !c.data.hasSignedConsent
    );
    return parentNeeds || childNeeds;
}

get saveDisabled() {
    return this.needsConsent && !this.consentAccepted;
}

handleConsentToggle(event) {
    this.consentAccepted = event.target.checked;
}

    /* ---------------- INIT ---------------- */

    loadInitDetails() {
        this.isLoading = true;
        getAllInitDetails()
            .then((result) => {
                this.relationshipOptions = (result.Relationships || []).map((o) => ({
                    label: o.label,
                    value: o.value
                }));
                this.dayOptions = (result.Days || []).map((o) => ({ label: o.label, value: o.value }));
                this.monthOptions = (result.Months || []).map((o) => ({ label: o.label, value: o.value }));
                this.yearOptions = (result.Years || []).map((o) => ({ label: o.label, value: o.value }));
            })
            .catch((error) => this.handleError(error))
            .finally(() => {
                this.isLoading = false;
            });
    }

    /* ---------------- GETTERS ---------------- */

    get hasParentContact() {
        return !!this.parentContactId;
    }

    get hasChildren() {
        return this.childClients.length > 0;
    }

    get childCount() {
        return this.childClients.length;
    }

    // Decorates each child with display-only fields the template needs:
    // 1-based label and avatar initials derived from current name entry.
    

    /* ---------------- PARENT SEARCH ---------------- */

    handleParentSearchChange(event) {
        this.pSearchString = event.target.value;
        if (!this.pSearchString) {
            this.pShowSearchPanel = false;
            return;
        }
        getSearchRecordEO({ searchString: this.pSearchString, IsChild: false, Family: '' })
            .then((result) => {
                //this.searchResults = (result || []).map((r) => ({ ...r, initials: initialsFromName(r.Name) }));
                this.searchResults = (result || []).map((r, i) => ({
    ...r,
    initials: initialsFromName(r.Name),
    rowKey: r.recId || `${r.Id}-${i}`
}));
                this.pShowSearchPanel = this.searchResults.length > 0;
                if (this.searchResults.length === 0) {
                    this.showToast('Warning', 'No Clients Found.', 'warning');
                }
            })
            .catch((error) => this.handleError(error));
    }

    handleSelectParentResult(event) {
        const index = event.currentTarget.dataset.index;
        const record = this.searchResults[index];
        this.pShowSearchPanel = false;
        this.pSearchString = record.Name;
        this.parentContactId = record.Id; 
        this.loadParentContactDetails();
    }

    handleClearParent() {
        this.parentContactId = '';
        this.pSearchString = '';
        this.parentClient = emptyClient();
        this.parentFamilyMembers = [];
        this.childClients = [];
        this.consentAccepted = false;
    }

    // Pulls an already-linked family member into an editable child card,
    // reusing the same load path as picking a result from child search.
  

    /* ---------------- PARENT LOAD ---------------- */

    loadParentContactDetails() {
        if (!this.parentContactId) {
            return;
        }
        this.isLoading = true;
        getAllContactDetailsEO({
            ConId: this.parentContactId
        })
            .then((result) => {
                this.parentClient = { ...emptyClient(), ...result.ParentClient };

                const rt = result.ParentClient?.Contact?.RecordType?.DeveloperName;
                if (rt === 'Business' || rt === 'Organization') {
                    this.parentClient.isOrganization = true;
                }
                this.consentAccepted = !!result.ParentClient?.hasSignedConsent;


                this.pSearchString = result.ParentClient?.Contact?.Name || this.pSearchString;
                this.conRelId = '';

                const childContacts = result.ChildContacts || [];
this.childClients = childContacts.map((con) => {
    const wrapper = emptyChildWrapper();
    wrapper.contactId = con.Id;
    wrapper.searchString = `${con.FirstName || ''} ${con.LastName || ''}`.trim();
    wrapper.data = { ...emptyClient(), Contact: { ...emptyClient().Contact, ...con } };
    return wrapper;
});
this.childClients.forEach((_, idx) => this.loadChildContactDetails(idx));

                if (result.errMsg) {
                    this.exceptionError = result.errMsg;
                    this.showToast('Error', result.errMsg, 'error');
                }
            })
            .catch((error) => this.handleError(error))
            .finally(() => {
                this.isLoading = false;
            });
    }

    /* ---------------- CHILD MANAGEMENT ---------------- */

    handleAddChild() {
        const wrapper = emptyChildWrapper();
        this.childClients = [...this.childClients, wrapper];
    }

    handleRemoveChild(event) {
        const index = Number(event.currentTarget.dataset.index);
        this.childClients = this.childClients.filter((_, i) => i !== index);
    }

    handleChildSearchChange(event) {
        const index = Number(event.target.dataset.index);
        const searchString = event.target.value;

        this.childClients = this.childClients.map((c, i) =>
            i === index ? { ...c, searchString } : c
        );

        if (!searchString) {
            this.childClients = this.childClients.map((c, i) =>
                i === index ? { ...c, showSearchPanel: false } : c
            );
            return;
        }

        const isChild = !this.childClients[index].data.Contact.Is_Adult__c;

        getSearchRecordEO({ searchString, IsChild: isChild, Family: '' })
            .then((result) => {
                //this.searchResults = (result || []).map((r) => ({ ...r, initials: initialsFromName(r.Name) }));
                this.searchResults = (result || []).map((r, i) => ({
    ...r,
    initials: initialsFromName(r.Name),
    rowKey: r.recId || `${r.Id}-${i}`
}));
                const hasResults = this.searchResults.length > 0;
                this.childClients = this.childClients.map((c, i) =>
                    i === index ? { ...c, showSearchPanel: hasResults } : c
                );
                if (!hasResults) {
                    this.showToast('Warning', 'No Clients Found.', 'warning');
                }
            })
            .catch((error) => this.handleError(error));
    }

    handleSelectChildResult(event) {
        const resultIndex = event.currentTarget.dataset.index;
        const childIndex = Number(event.currentTarget.dataset.childIndex);
        const record = this.searchResults[resultIndex];

        this.childClients = this.childClients.map((c, i) => {
            if (i !== childIndex) return c;
            return {
                ...c,
                showSearchPanel: false,
                searchString: record.Name,
                contactId: record.Id
            };
        });

        this.loadChildContactDetails(childIndex);
    }

    loadChildContactDetails(childIndex) {
        const child = this.childClients[childIndex];
        if (!child || !child.contactId) {
            return;
        }
        this.isLoading = true;
        getAllContactDetailsEO({
            ConId: child.contactId
        })
            .then((result) => {
                const data = { ...emptyClient(), ...result.ParentClient };

                this.childClients = this.childClients.map((c, i) =>
                    i === childIndex ? { ...c, data} : c
                );
            })
            .catch((error) => this.handleError(error))
            .finally(() => {
                this.isLoading = false;
            });
    }

    /* ---------------- FIELD HANDLERS ---------------- */

    handleParentFieldChange(event) {
        const path = event.target.dataset.field;
        if (!path) return;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        this.parentClient = this.setPath({ ...this.parentClient }, path, value);
    }

    handleChildFieldChange(event) {
        const path = event.target.dataset.field;
        const index = Number(event.target.dataset.index);
        if (!path || Number.isNaN(index)) return;
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

        this.childClients = this.childClients.map((c, i) => {
            if (i !== index) return c;
            return { ...c, data: this.setPath({ ...c.data }, path, value) };
        });
    }

    handleParentOrgToggle(event) {
        this.parentClient = { ...this.parentClient, isOrganization: event.target.checked };
    }

    setPath(obj, path, value) {
        const parts = path.split('.');
        let cursor = obj;
        for (let i = 0; i < parts.length - 1; i++) {
            cursor[parts[i]] = { ...cursor[parts[i]] };
            cursor = cursor[parts[i]];
        }
        cursor[parts[parts.length - 1]] = value;
        return obj;
    }

    /* ---------------- VALIDATION ---------------- */

    validateBeforeSave() {
        if (this.needsConsent && !this.consentAccepted) {
    this.showToast('Error', 'Please review and accept the consent before saving.', 'error');
    return false;
}
        const p = this.parentClient;
        if (!p.Contact.FirstName) {
            this.showToast('Error', 'Required fields missing - Enter First Name', 'error');
            //this.exceptionError ='Required fields missing - Enter First Name';
            return false;
        }
        if (!p.Contact.LastName) {
            this.showToast('Error', 'Required fields missing - Enter Last Name', 'error');
            return false;
        }
        const hasContactInfo = p.Contact.Email || p.Contact.MobilePhone;
        if (!hasContactInfo) {
            this.showToast(
                'Error',
                'The minimum amount of information needed to create a client is First Name, Last Name and 1 of (Email, Mobile)',
                'error'
            );
            return false;
        }
        const emailpattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        if (p.Contact.Email && !emailpattern.test(p.Contact.Email)) {
            this.showToast('Error', 'Invalid email address', 'error');
            return false;
        }
        const phonepattern = /^\d{10}$/;
        if (p.Contact.MobilePhone && !phonepattern.test(p.Contact.MobilePhone)) {
            this.showToast('Error', 'Please enter a 10-digit phone number e.g., 9053334444', 'error');
            return false;
        }

        for (const child of this.childClients) {
            if (!child.data.Contact.FirstName || !child.data.Contact.LastName) {
                this.showToast('Error', 'Required fields missing for a Child Client - First and Last Name are required', 'error');
                return false;
            }
        }

        return true;
    }

    /* ---------------- SAVE ---------------- */
    // SaveRecordsEO now accepts a List<String> of JSON-serialized child
    // clients (ChildClientsJson), so every row in childClients is sent and
    // persisted server-side, each linked to the parent via ReportsToId.

    handleSave() {
        this.handleSaveInternal(false);
    }

    handleSaveAndNew() {
        this.handleSaveInternal(true);
        this.parentContactId = '';
    this.pSearchString = '';
    this.parentClient = emptyClient();
    this.childClients = [];
    this.searchResults = [];
    this.pShowSearchPanel = false;
    this.exceptionError = '';
    }

   handleSaveInternal(closeAfter) {
    if (!this.validateBeforeSave()) return;
    this.isLoading = true;
    this.persistRecords(closeAfter);
    
}

    // If there's at least one child and the parent doesn't already belong
    // to a family, create a shared Family__c (Relationship__c) record and
    // stamp its Id onto the parent and every child's ConRel before saving.
    // Without this, each Contact_Relationship__c gets saved independently
    // with Family__c = null and the two people are never actually linked.
 

    persistRecords(closeAfter) {
        const childClientsJson = this.childClients.map((c) => JSON.stringify(c.data));
        console.log('consentAccepted: '+this.consentAccepted+', consentMessage: '+this.consentMessage+', requireConsent: '+this.requireConsent);
        return SaveRecordsEO({
            ParentClient: JSON.stringify(this.parentClient),
            ChildClientsJson: childClientsJson,
            ConsentGiven: this.requireConsent ? this.consentAccepted : false,
            ConsentMessage: this.consentMessage
        })
            .then((result) => {
                if (result.errMsg) {
                    this.exceptionError = result.errMsg;
                    this.showToast('Error', result.errMsg, 'error');
                    return;
                }
                this.parentClient = { ...emptyClient(), ...result.ParentClient };
                this.parentContactId = result.ParentClient.Contact.Id;
                this.pSearchString = `${result.ParentClient.Contact.FirstName} ${result.ParentClient.Contact.LastName}`;

                // Re-hydrate childClients from the server's ChildClients response
                // so newly-created child Ids (and ReportsToId) are reflected
                // in the UI without requiring a full reload.
                const savedChildren = result.ChildClients || [];
                this.childClients = savedChildren.map((data) => {
                    const wrapper = emptyChildWrapper();
                    wrapper.data = { ...emptyClient(), ...data };
                    wrapper.contactId = data.Contact?.Id || '';
                    wrapper.searchString = data.Contact
                        ? `${data.Contact.FirstName || ''} ${data.Contact.LastName || ''}`.trim()
                        : '';
                    return wrapper;
                });

                this.showToast('Success', 'Client saved successfully', 'success');

                if (closeAfter) {
                    this.childClients = [];
                    this.consentAccepted = false;
                    this.parentContactId = '';
    this.pSearchString = '';
    this.parentClient = emptyClient();
    this.searchResults = [];
    this.pShowSearchPanel = false;
    this.exceptionError = '';
                }
            })
            .catch((error) => this.handleError(error))
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleCancel() {
       // window.history.back();
    //window.location.reload();
    this.parentContactId = '';
    this.pSearchString = '';
    this.parentClient = emptyClient();
    this.childClients = [];
    this.searchResults = [];
    this.pShowSearchPanel = false;
    this.exceptionError = '';
    }

    /* ---------------- UTIL ---------------- */

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleError(error) {
        this.isLoading = false;
        const message = error?.body?.message || error?.message || 'An unknown error occurred.';
        this.exceptionError = message;
        this.showToast('Error', message, 'error');
    }
  

get childConsentStatuses() {
    // Only meaningful when the feature is on; used to show a per-child badge
    return this.childClients.map((c) => ({
        key: c.key,
        signed: this.requireConsent && c.data.Contact.Is_Adult__c === true && !!c.data.hasSignedConsent
    }));
}
  
get parentConsentSigned() {
    return this.requireConsent && !!this.parentClient.hasSignedConsent;
}

get parentNeedsConsentAction() {
    return this.requireConsent && !this.parentClient.hasSignedConsent;
}
/*get childClientsForDisplay() {
        return this.childClients.map((c, i) => ({
            ...c,
            displayLabel: c.data.Contact.FirstName || c.data.Contact.LastName
                ? `${c.data.Contact.FirstName} ${c.data.Contact.LastName}`.trim()
                : `Child ${i + 1}`,
            initials: initialsFromFirstLast(c.data.Contact.FirstName, c.data.Contact.LastName)
        }));
    }*/

get childClientsForDisplay() {
    return this.childClients.map((c, i) => {
        const isAdult = c.data.Contact.Is_Adult__c === true;
        const signed = this.requireConsent && isAdult && !!c.data.hasSignedConsent;
        const needsAction = this.requireConsent && isAdult && !c.data.hasSignedConsent;
        return {
            ...c,
            displayLabel: c.data.Contact.FirstName || c.data.Contact.LastName
                ? `${c.data.Contact.FirstName} ${c.data.Contact.LastName}`.trim()
                : `Child ${i + 1}`,
            initials: initialsFromFirstLast(c.data.Contact.FirstName, c.data.Contact.LastName),
            consentSigned: signed,
            needsConsentAction: needsAction
        };
    });
}
handleCloseError() {
    this.exceptionError = null;
}
}