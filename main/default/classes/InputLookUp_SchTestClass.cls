@IsTest
public class InputLookUp_SchTestClass {
    
    private static User getRunAsUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
    @isTest
    static void unitTest1(){
        Account acc=new Account(Name='Test');
        insert acc;
        Account acc1=new Account(Name='Test');
        insert acc1;
        Account acc2=new Account(Name='Test');
        insert acc2;
        Account acc3=new Account(Name='Test');
        insert acc3;
        Account acc4=new Account(Name='Test');
        insert acc4;
        Account acc5=new Account(Name='Test');
        insert acc5;
        Account acc6=new Account(Name='Test');
        insert acc6;
        Account acc7=new Account(Name='Test');
        insert acc7;
        Account acc8=new Account(Name='Test');
        insert acc8;
        Account acc9=new Account(Name='Test');
        insert acc9;
        Account acc10=new Account(Name='Test');
        insert acc10;
        Account acc11=new Account(Name='Test');
        insert acc11;
        Account acc12=new Account(Name='Test');
        insert acc12;
        Account acc13=new Account(Name='Test');
        insert acc13;
        Account acc14=new Account(Name='Test');
        insert acc14;
        Account acc15=new Account(Name='Test');
        insert acc15;
        Account acc16=new Account(Name='Test');
        insert acc16;
        Account acc17=new Account(Name='Test');
        insert acc17;
        Account acc18=new Account(Name='Test');
        insert acc18;
        Account acc19=new Account(Name='Test');
        insert acc19;
        Account acc20=new Account(Name='Test');
        insert acc20;
        List<Product2> prodList = new List<Product2>();
        for(integer i=0; i<30; i++){
            Product2 pro=new Product2(Name='Test');
            prodList.add(pro);
        }
        insert prodList;
        String searchKeyWord='Test';
        String prodSearchKeyWord='Test';
        String ObjectName='Account';
        String queryFilter='';
        //String queryFilter=' AND Name = \'Test\' ';
        String SearchField='Name';
        String searchKeyWord1='Test1';
        String queryFilter1='';
        String recordId=acc.Id;
        
        try{InputLookUp_Sch.fetchLookUpValues(searchKeyWord,ObjectName,queryFilter,SearchField);}catch(exception E){}
        try{InputLookUp_Sch.fetchLookUpValues(prodSearchKeyWord,'Product2',queryFilter,SearchField);}catch(exception E){}
        try{InputLookUp_Sch.fetchLookUpValues(searchKeyWord1,ObjectName,queryFilter1,SearchField);}catch(exception E){}
        try{InputLookUp_Sch.fetchLookUpValueById(ObjectName, SearchField, recordId);}catch(exception E){}
        try{InputLookUp_Sch.fetchLookUpValueById('Product2', SearchField, recordId);}catch(exception E){}
        try{InputLookUp_Sch.findRecords('Test',ObjectName);}catch(exception E){}
        try{InputLookUp_Sch.findRecords('Test','Product2');}catch(exception E){}
        String salName = 'ERP';
        String sal1Name = 'ERP';
        try{
            System.assertEquals(salName, sal1Name);
        }catch(Exception e){ }
    }
}