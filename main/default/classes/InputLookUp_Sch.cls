// public class InputLookUp_Sch {
// adnan  updated class to with sharing

public with sharing class InputLookUp_Sch {
     @AuraEnabled                                                           //adnan changed param to camel case :- ObjectName-> objectName and SearchField -> searchField.. change reflected in SearchCompSch.js too
    public static List < sObject > fetchLookUpValues(String searchKeyWord, String objectName,String queryFilter,String searchField) {
        system.debug('ObjectName-->' + objectName+'  ,queryFilter==>'+queryFilter);
        String searchKey ='%' + String.escapeSingleQuotes(searchKeyWord) + '%';
        queryFilter = (String.isBlank(queryFilter))? '' : queryFilter;
        List < sObject > returnList = new List < sObject > ();
        Integer lim = 20;
        // Create a Dynamic SOQL Query For Fetch Record List with LIMIT 10
        //String sQuery =  'select id, ' +String.escapeSingleQuotes(searchField) + ' from ' +String.escapeSingleQuotes(ObjectName) + ' where ' +String.escapeSingleQuotes(searchField) + ' LIKE: searchKey ';//+String.valueOf(queryFilter)+' order by createdDate DESC'; //LastModifiedDate limit 6
        String sQuery =  'select id, ' + searchField + ' from ' + objectName + ' where ' + searchField + ' LIKE :searchKey ';
        if (!String.isBlank(queryFilter)) {
            sQuery += ' AND ' + queryFilter + ' ';
        }

        sQuery += ' ORDER BY CreatedDate DESC LIMIT 50';
        system.debug('sQuery==>' + sQuery);
        List < sObject > lstOfRecords = Database.query(sQuery);
        system.debug('lstOfRecords==>' + lstOfRecords);
        for (sObject obj: lstOfRecords) {
            returnList.add(obj);
        }
        //adnan changed to camel case NameLength,Index,NameLengthRecord
        Integer nameLength=0;
        Integer index=0;
        list<sObject> returnListFinal=new list<sObject>();
        returnListFinal.AddAll(returnList);
        try{
        if(returnList.size()>lim && String.isNotEmpty(searchKeyWord)){
          //  returnListFinal.clear();
            for(Integer i=0; i<returnList.size(); i++){
                String nm=(String)returnList[i].get('Name');
                Integer nameLengthRecod=nm.length();
                if(i==0){ nameLength=nameLengthRecod; }               //adnan brackets
                if(NameLength>nameLengthRecod){   nameLength=nameLengthRecod;    index=i;
                }
            }
          for(Integer i=0; i<lim; i++){
                returnListFinal.add(returnList[i]);
          }
          sObject firstObj=returnList[index];
          returnListFinal.remove(0);
          returnListFinal.add(0,firstObj);
          returnList=returnListFinal;
        } else{ returnListFinal=returnList;}  // adnan brackets

        if(returnListFinal.size()>lim){
        list<sObject> recordList=new list<sObject>();  //adnan changed to camel case RecordList
        recordList.AddAll(returnListFinal);
        returnListFinal.clear();
        for(Integer i=0; i<lim; i++){
                returnListFinal.add(recordList[i]);
         }
        }
            system.debug('returnListFinal==>' + returnListFinal);
       }catch(Exception ex){ System.debug('Exception in fetchLookUpValues method: '+ex.getMessage()); }

        return returnListFinal;
    }
    @AuraEnabled                              //adnan changed Case of ObjectName and SearchField and in search comp
    public static sObject fetchLookUpValueById(String objectName,String searchField,String recordId) {
        String sQuery =  'SELECT Id, ' +String.escapeSingleQuotes(searchField) + ' FROM ' +String.escapeSingleQuotes(objectName) + ' WHERE Id =\''+String.escapeSingleQuotes(recordId)+'\' LIMIT 1000';
        system.debug('fetchLookUpValueById sQuery==>'+sQuery);
        List < sObject > lstOfRecords = Database.query(sQuery);
        if(lstOfRecords.size()>0){return lstOfRecords[0];} return null; //adnan brackets for if
    }

    @AuraEnabled(cacheable=true)
    public static List<sobject> findRecords(String searchKey, String objectName){
        string searchText = '\'' + String.escapeSingleQuotes(searchKey) + '%\'';
        string query = 'SELECT Id, Name FROM ' +String.escapeSingleQuotes(objectName)+ ' WHERE Name LIKE '+String.escapeSingleQuotes(searchText)+' LIMIT 10';
        system.debug('query old: '+query);
        return Database.query('SELECT Id, Name FROM ' +String.escapeSingleQuotes(objectName)+ ' WHERE Name LIKE '+String.escapeSingleQuotes(searchText)+' LIMIT 10');
    }

}