program TestDemo;

{$APPTYPE CONSOLE}

{
  Demo program - Pokazuje kako se koristi BDEFireDACBridge
  
  Ovaj primer pokazuje:
  1. Povezivanje na bazu
  2. Izvršavanje SQL upita
  3. Pozivanje stored procedura
  4. Rad sa podacima kroz dataset
}

uses
  System.SysUtils,
  Data.DB,
  BDEFireDACBridge;

var
  Connection: TBDEFireDACConnection;
  Query: TBDEFireDACQuery;
  StoredProc: TBDEFireDACStoredProc;

procedure TestConnection;
begin
  WriteLn('=== TEST 1: Povezivanje na bazu ===');
  
  Connection := TBDEFireDACConnection.Create(nil);
  try
    // Ovako izgleda BDE kod - NIŠTA SE NE MENJA!
    Connection.DatabaseName := 'C:\Data\MYDB.FDB';
    Connection.Params.Add('User_Name=SYSDBA');
    Connection.Params.Add('Password=masterkey');
    Connection.Connected := True;
    
    WriteLn('✓ Konekcija uspešna');
    
    Connection.Close;
    WriteLn('✓ Konekcija zatvorena');
  finally
    Connection.Free;
  end;
  
  WriteLn;
end;

procedure TestSimpleQuery;
begin
  WriteLn('=== TEST 2: Jednostavan SQL upit ===');
  
  Connection := TBDEFireDACConnection.Create(nil);
  Query := TBDEFireDACQuery.Create(nil);
  try
    // Povezivanje
    Connection.DatabaseName := 'C:\Data\MYDB.FDB';
    Connection.Params.Add('User_Name=SYSDBA');
    Connection.Params.Add('Password=masterkey');
    Connection.Connected := True;
    
    // ORIGINALNI BDE KOD - IDENTIČNO!
    Query.DatabaseConnection := Connection;
    Query.SQL.Clear;
    Query.SQL.Add('SELECT * FROM CUSTOMERS');
    Query.SQL.Add('WHERE COUNTRY = :COUNTRY');
    Query.Params.ParamByName('COUNTRY').AsString := 'Serbia';
    Query.Open;
    
    WriteLn('✓ Upit izvršen');
    WriteLn('Broj zapisa: ', Query.RecordCount);
    
    // Prolazak kroz podatke - ISTO KAO BDE
    Query.First;
    while not Query.Eof do
    begin
      WriteLn('  Kupac: ', Query.FieldByName('NAME').AsString);
      Query.Next;
    end;
    
    Query.Close;
  finally
    Query.Free;
    Connection.Free;
  end;
  
  WriteLn;
end;

procedure TestStoredProcedure;
begin
  WriteLn('=== TEST 3: Stored Procedure ===');
  
  Connection := TBDEFireDACConnection.Create(nil);
  StoredProc := TBDEFireDACStoredProc.Create(nil);
  try
    Connection.DatabaseName := 'C:\Data\MYDB.FDB';
    Connection.Params.Add('User_Name=SYSDBA');
    Connection.Params.Add('Password=masterkey');
    Connection.Connected := True;
    
    // ORIGINALNI BDE KOD ZA STORED PROCEDURE
    StoredProc.DatabaseConnection := Connection;
    StoredProc.StoredProcName := 'GET_CUSTOMER_BALANCE';
    
    // Input parametar
    StoredProc.Params.ParamByName('CUSTOMER_ID').AsInteger := 123;
    
    // Izvršavanje
    StoredProc.ExecProc;
    
    WriteLn('✓ Procedura izvršena');
    
    // Output parametar
    WriteLn('Stanje: ', StoredProc.Params.ParamByName('BALANCE').AsFloat:0:2);
    
  finally
    StoredProc.Free;
    Connection.Free;
  end;
  
  WriteLn;
end;

procedure TestTransaction;
begin
  WriteLn('=== TEST 4: Transakcije ===');
  
  Connection := TBDEFireDACConnection.Create(nil);
  Query := TBDEFireDACQuery.Create(nil);
  try
    Connection.DatabaseName := 'C:\Data\MYDB.FDB';
    Connection.Params.Add('User_Name=SYSDBA');
    Connection.Params.Add('Password=masterkey');
    Connection.Connected := True;
    
    Query.DatabaseConnection := Connection;
    
    // BDE transakcija - IDENTIČAN KOD
    Connection.StartTransaction;
    try
      Query.SQL.Text := 'UPDATE CUSTOMERS SET BALANCE = BALANCE - 100 WHERE ID = 1';
      Query.ExecSQL;
      WriteLn('✓ Izvršena prva komanda, izmenjeno redova: ', Query.RowsAffected);
      
      Query.SQL.Text := 'UPDATE CUSTOMERS SET BALANCE = BALANCE + 100 WHERE ID = 2';
      Query.ExecSQL;
      WriteLn('✓ Izvršena druga komanda, izmenjeno redova: ', Query.RowsAffected);
      
      Connection.Commit;
      WriteLn('✓ Transakcija commit-ovana');
    except
      on E: Exception do
      begin
        Connection.Rollback;
        WriteLn('✗ Greška: ', E.Message);
        WriteLn('✓ Transakcija rollback-ovana');
      end;
    end;
    
  finally
    Query.Free;
    Connection.Free;
  end;
  
  WriteLn;
end;

procedure TestDataSetNavigation;
begin
  WriteLn('=== TEST 5: Navigacija kroz dataset ===');
  
  Connection := TBDEFireDACConnection.Create(nil);
  Query := TBDEFireDACQuery.Create(nil);
  try
    Connection.DatabaseName := 'C:\Data\MYDB.FDB';
    Connection.Params.Add('User_Name=SYSDBA');
    Connection.Params.Add('Password=masterkey');
    Connection.Connected := True;
    
    Query.DatabaseConnection := Connection;
    Query.SQL.Text := 'SELECT * FROM PRODUCTS ORDER BY NAME';
    Query.Open;
    
    WriteLn('Ukupno proizvoda: ', Query.RecordCount);
    
    // BDE navigacija - POTPUNO ISTO
    Query.First;
    WriteLn('Prvi: ', Query.FieldByName('NAME').AsString);
    
    Query.Last;
    WriteLn('Poslednji: ', Query.FieldByName('NAME').AsString);
    
    Query.Prior;
    WriteLn('Prethodni: ', Query.FieldByName('NAME').AsString);
    
    Query.Next;
    WriteLn('Sledeći: ', Query.FieldByName('NAME').AsString);
    
    // Locate - kao u BDE
    if Query.Locate('NAME', 'Laptop', []) then
      WriteLn('✓ Pronađen: ', Query.FieldByName('NAME').AsString)
    else
      WriteLn('✗ Nije pronađen');
    
    Query.Close;
  finally
    Query.Free;
    Connection.Free;
  end;
  
  WriteLn;
end;

begin
  try
    WriteLn('================================================');
    WriteLn('  BDE-FireDAC Bridge - Demo Program');
    WriteLn('  Pokazuje identično ponašanje sa BDE kodom');
    WriteLn('================================================');
    WriteLn;
    
    // Napomena: Ovi testovi zahtevaju pravu Firebird bazu
    // Za proof-of-concept, prilagodi connection string
    
    WriteLn('NAPOMENA: Primeri koriste fiktivne putanje.');
    WriteLn('Za pravi test, promeni DatabaseName na pravu bazu.');
    WriteLn;
    
    // Odkomentiraj kada imaš pravu bazu:
    // TestConnection;
    // TestSimpleQuery;
    // TestStoredProcedure;
    // TestTransaction;
    // TestDataSetNavigation;
    
    WriteLn('Demo završen. Pritisni Enter...');
    ReadLn;
    
  except
    on E: Exception do
    begin
      WriteLn('GREŠKA: ', E.ClassName, ': ', E.Message);
      ReadLn;
    end;
  end;
end.
