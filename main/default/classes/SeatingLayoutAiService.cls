/**
 * @description Asks Google Gemini for a seating layout, from a picture of the room or from a description.
 * The address and key are read from the "Gemini" entry of the CredentialsSCH__c custom setting. Every
 * problem is returned as a message that starts with 'Error:', which the event builder shows to the user.
 */
public with sharing class SeatingLayoutAiService {

    private static final String IMAGE_PROMPT = 'Analyze the image of a seating plan. Identify each visible seat or box '
        + 'precisely, even if partially obscured. Count all seats and represent as a JSON 2D array (1=seat,0=empty). '
        + 'Return only JSON.';
    private static final String TEXT_INSTRUCTION = 'You are an expert event seating layout generator. Analyze the user '
        + 'prompt description and output a 2D JSON matrix representation (an array of arrays where 1 represents a seat '
        + 'and 0 represents an aisle/empty space). Example: [[1,1,0,1,1],[1,1,0,1,1]]. Return ONLY valid JSON matrix. '
        + 'Do not include markdown fences, comments, or explanations.';
    private static final String NOT_SET_UP = 'Error: Gemini API credentials not found under key "Gemini" in CredentialsSCH__c.';

    private class LayoutException extends Exception {}

    /**
     * @description Reads the seating layout shown in a picture.
     * @param base64Image Base64 content of the picture, with or without a data: prefix.
     * @return Layout JSON, or a message that starts with 'Error:'.
     */
    public static String readLayoutFromImage(String base64Image) {
        String imageData = base64Image != null && base64Image.startsWith('data:image')
            ? base64Image.substringAfter(',')
            : base64Image;
        List<Object> parts = new List<Object>{
            new Map<String, Object>{ 'text' => IMAGE_PROMPT },
            new Map<String, Object>{ 'inlineData' => new Map<String, Object>{ 'mimeType' => 'image/jpeg', 'data' => imageData } }
        };
        return askGemini(parts, '');
    }

    /**
     * @description Creates a seating layout from a description of the room.
     * @param promptText Description of the room.
     * @return Layout JSON, or a message that starts with 'Error:'.
     */
    public static String generateLayout(String promptText) {
        if (String.isBlank(promptText)) {
            return 'Error: Prompt cannot be empty.';
        }
        List<Object> parts = new List<Object>{
            new Map<String, Object>{ 'text' => TEXT_INSTRUCTION + '\nUser prompt: ' + promptText }
        };
        return askGemini(parts, 'Error: Empty response from AI.');
    }

    private static String askGemini(List<Object> parts, String emptyAnswer) {
        HttpResponse response;
        try {
            response = send(getCredential(), parts);
        } catch (LayoutException e) {
            return e.getMessage();
        } catch (CalloutException e) {
            return 'Error: Callout failed. Exception: ' + e.getMessage();
        }
        if (response.getStatusCode() != 200) {
            return 'Error: API call failed with status ' + response.getStatusCode() + '. Response: ' + response.getBody();
        }
        try {
            return readText(response.getBody(), emptyAnswer);
        } catch (Exception e) {
            return 'Error: Failed to parse API response.';
        }
    }

    private static CredentialsSCH__c getCredential() {
        CredentialsSCH__c credential = CredentialsSCH__c.getAll().get('Gemini');
        if (credential == null || String.isBlank(credential.URL__c) || String.isBlank(credential.Encrypted_Key__c)) {
            throw new LayoutException(NOT_SET_UP);
        }
        return credential;
    }

    // The key is sent in a header, because addresses end up in logs.
    private static HttpResponse send(CredentialsSCH__c credential, List<Object> parts) {
        Map<String, Object> body = new Map<String, Object>{
            'contents' => new List<Object>{ new Map<String, Object>{ 'parts' => parts } }
        };
        HttpRequest request = new HttpRequest();
        request.setEndpoint(credential.URL__c);
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('x-goog-api-key', credential.Encrypted_Key__c);
        request.setBody(JSON.serialize(body));
        request.setTimeout(120000);
        return new Http().send(request);
    }

    private static String readText(String responseBody, String emptyAnswer) {
        Map<String, Object> answer = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
        List<Object> candidates = (List<Object>) answer.get('candidates');
        if (candidates == null || candidates.isEmpty()) {
            return emptyAnswer;
        }
        Map<String, Object> content = (Map<String, Object>) ((Map<String, Object>) candidates.get(0)).get('content');
        List<Object> textParts = (List<Object>) content.get('parts');
        if (textParts == null || textParts.isEmpty()) {
            return emptyAnswer;
        }
        return (String) ((Map<String, Object>) textParts.get(0)).get('text');
    }
}
