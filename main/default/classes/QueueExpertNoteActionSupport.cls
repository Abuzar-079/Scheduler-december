/**
 * @description Note actions for queue expert. The screen creates and deletes notes with Lightning Data Service, so the
 *              server only lists them.
 */
public with sharing class QueueExpertNoteActionSupport {
    /**
     * @description Returns notes related to the provided parent registration.
     * @param parentId Parent registration identifier whose notes should be returned.
     * @return Notes associated with the parent registration.
     */
    public static List<Note> getNotesByParent(Id parentId) {
        QueueExpertAccessSupport.assertNoteReadAccess(parentId);
        return QueueExpertNoteRecordAccessSupport.getNotes(parentId);
    }
}
