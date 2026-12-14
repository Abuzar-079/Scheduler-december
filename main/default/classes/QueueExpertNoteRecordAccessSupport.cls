/**
 * @description Reads the notes of a registration for queue expert.
 */
public with sharing class QueueExpertNoteRecordAccessSupport {
    private static final Integer MAX_NOTES = 1000;

    /**
     * @description Returns the notes of a record that the running user may see, oldest first.
     * @param parentId Record the notes belong to.
     * @return Notes of the record.
     */
    public static List<Note> getNotes(Id parentId) {
        return [
            SELECT Id, Title, ParentId
            FROM Note
            WHERE ParentId = :parentId
            WITH USER_MODE
            ORDER BY CreatedDate ASC
            LIMIT :MAX_NOTES
        ];
    }
}
