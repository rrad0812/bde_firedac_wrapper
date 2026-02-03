# Praktični primeri migracije BDE → FireDAC

## Primer 1: Forma sa TQuery komponentama

**PRE - BDE**:

```pascal
unit Unit1;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, DB, DBTables, Grids, DBGrids;

type
  TForm1 = class(TForm)
    Database1: TDatabase;
    Query1: TQuery;
    DataSource1: TDataSource;
    DBGrid1: TDBGrid;
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

procedure TForm1.FormCreate(Sender: TObject);
begin
  Database1.DatabaseName := 'C:\Data\FIRMA.FDB';
  Database1.Params.Add('USER NAME=SYSDBA');
  Database1.Params.Add('PASSWORD=masterkey');
  Database1.Connected := True;
end;

procedure TForm1.Button1Click(Sender: TObject);
begin
  Query1.Close;
  Query1.SQL.Clear;
  Query1.SQL.Add('SELECT * FROM KUPCI');
  Query1.SQL.Add('WHERE GRAD = :GRAD');
  Query1.Params.ParamByName('GRAD').AsString := 'Beograd';
  Query1.Open;
end;

end.
```

**POSLE FireDac**:

```pascal
unit Unit1;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, DB, Grids, DBGrids,
  BDEFireDACBridge;  // <-- DODATO: Wrapper unit

type
  TForm1 = class(TForm)
    Database1: TBDEFireDACConnection;  // <-- IZMENJENO: TDatabase -> TBDEFireDACConnection
    Query1: TBDEFireDACQuery;          // <-- IZMENJENO: TQuery -> TBDEFireDACQuery
    DataSource1: TDataSource;
    DBGrid1: TDBGrid;
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

procedure TForm1.FormCreate(Sender: TObject);
begin
  // SVE OSTAJE ISTO!
  Database1.DatabaseName := 'C:\Data\FIRMA.FDB';
  Database1.Params.Add('USER NAME=SYSDBA');
  Database1.Params.Add('PASSWORD=masterkey');
  Database1.Connected := True;
end;

procedure TForm1.Button1Click(Sender: TObject);
begin
  // SVE OSTAJE ISTO!
  Query1.Close;
  Query1.SQL.Clear;
  Query1.SQL.Add('SELECT * FROM KUPCI');
  Query1.SQL.Add('WHERE GRAD = :GRAD');
  Query1.Params.ParamByName('GRAD').AsString := 'Beograd';
  Query1.Open;
end;

end.
```

### DFM izmene

**PRE**:

```pascal
object Database1: TDatabase
  DatabaseName = 'FIRMA'
  Connected = False
end

object Query1: TQuery
  DatabaseName = 'FIRMA'
  SQL.Strings = (
    'SELECT * FROM KUPCI')
end
```

**POSLE**:

```pascal
object Database1: TBDEFireDACConnection
  DatabaseName = 'FIRMA'
  Connected = False
end

object Query1: TBDEFireDACQuery
  DatabaseName = 'FIRMA'
  SQL.Strings = (
    'SELECT * FROM KUPCI')
end
```

---

## Primer 2: Stored Procedure poziv

**PRE (BDE)**:

```pascal
procedure TForm1.IzracunajStanje(KupacID: Integer);
var
  Stanje: Currency;
begin
  StoredProc1.StoredProcName := 'GET_STANJE_KUPCA';
  StoredProc1.Params.Clear;
  StoredProc1.Params.CreateParam(ftInteger, 'KUPAC_ID', ptInput);
  StoredProc1.Params.CreateParam(ftCurrency, 'STANJE', ptOutput);
  
  StoredProc1.Params.ParamByName('KUPAC_ID').AsInteger := KupacID;
  StoredProc1.ExecProc;
  
  Stanje := StoredProc1.Params.ParamByName('STANJE').AsCurrency;
  ShowMessage('Stanje: ' + CurrToStr(Stanje));
end;
```

**POSLE (Wrapper)**:

```pascal
procedure TForm1.IzracunajStanje(KupacID: Integer);
var
  Stanje: Currency;
begin
  // POTPUNO ISTO!
  StoredProc1.StoredProcName := 'GET_STANJE_KUPCA';
  StoredProc1.Params.Clear;
  StoredProc1.Params.CreateParam(ftInteger, 'KUPAC_ID', ptInput);
  StoredProc1.Params.CreateParam(ftCurrency, 'STANJE', ptOutput);
  
  StoredProc1.Params.ParamByName('KUPAC_ID').AsInteger := KupacID;
  StoredProc1.ExecProc;
  
  Stanje := StoredProc1.Params.ParamByName('STANJE').AsCurrency;
  ShowMessage('Stanje: ' + CurrToStr(Stanje));
end;
```

**Jedina izmena:** U deklaraciji `StoredProc1: TBDEFireDACStoredProc`

---

## Primer 3: Transakcija sa više upita

**PRE - BDE**:

```pascal
procedure TForm1.PrebaciFondove(IzRacuna, NaRacun: Integer; Iznos: Currency);
begin
  Database1.StartTransaction;
  try
    // Skini sa prvog računa
    Query1.SQL.Text := 'UPDATE RACUNI SET STANJE = STANJE - :IZNOS WHERE ID = :ID';
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('ID').AsInteger := IzRacuna;
    Query1.ExecSQL;
    
    // Dodaj na drugi račun
    Query1.SQL.Text := 'UPDATE RACUNI SET STANJE = STANJE + :IZNOS WHERE ID = :ID';
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('ID').AsInteger := NaRacun;
    Query1.ExecSQL;
    
    // Evidentiraj transakciju
    Query1.SQL.Text := 'INSERT INTO TRANSAKCIJE (IZ_RACUNA, NA_RACUN, IZNOS, DATUM) ' +
                       'VALUES (:IZ, :NA, :IZNOS, :DATUM)';
    Query1.Params.ParamByName('IZ').AsInteger := IzRacuna;
    Query1.Params.ParamByName('NA').AsInteger := NaRacun;
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('DATUM').AsDateTime := Now;
    Query1.ExecSQL;
    
    Database1.Commit;
    ShowMessage('Transfer uspešan!');
  except
    on E: Exception do
    begin
      Database1.Rollback;
      ShowMessage('Greška: ' + E.Message);
    end;
  end;
end;
```

**POSLE - Wrapper**:

```pascal
procedure TForm1.PrebaciFondove(IzRacuna, NaRacun: Integer; Iznos: Currency);
begin
  // APSOLUTNO ISTI KOD!
  Database1.StartTransaction;
  try
    Query1.SQL.Text := 'UPDATE RACUNI SET STANJE = STANJE - :IZNOS WHERE ID = :ID';
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('ID').AsInteger := IzRacuna;
    Query1.ExecSQL;
    
    Query1.SQL.Text := 'UPDATE RACUNI SET STANJE = STANJE + :IZNOS WHERE ID = :ID';
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('ID').AsInteger := NaRacun;
    Query1.ExecSQL;
    
    Query1.SQL.Text := 'INSERT INTO TRANSAKCIJE (IZ_RACUNA, NA_RACUN, IZNOS, DATUM) ' +
                       'VALUES (:IZ, :NA, :IZNOS, :DATUM)';
    Query1.Params.ParamByName('IZ').AsInteger := IzRacuna;
    Query1.Params.ParamByName('NA').AsInteger := NaRacun;
    Query1.Params.ParamByName('IZNOS').AsCurrency := Iznos;
    Query1.Params.ParamByName('DATUM').AsDateTime := Now;
    Query1.ExecSQL;
    
    Database1.Commit;
    ShowMessage('Transfer uspešan!');
  except
    on E: Exception do
    begin
      Database1.Rollback;
      ShowMessage('Greška: ' + E.Message);
    end;
  end;
end;
```

**Izmene:** NIŠTA! Samo deklaracija tipova.

---

## Primer 4: Dinamičko kreiranje query-a

**PRE - BDE**:

```pascal
function TDataModule1.DohvatiKupce(const Grad: string): TQuery;
var
  Q: TQuery;
begin
  Q := TQuery.Create(Self);
  Q.DatabaseName := 'FIRMA';
  Q.SQL.Text := 'SELECT * FROM KUPCI WHERE GRAD = :GRAD';
  Q.Params.ParamByName('GRAD').AsString := Grad;
  Q.Open;
  Result := Q;
end;
```

**POSLE - Wrapper**:

```pascal
function TDataModule1.DohvatiKupce(const Grad: string): TBDEFireDACQuery;
var
  Q: TBDEFireDACQuery;  // <-- JEDINA IZMENA!
begin
  Q := TBDEFireDACQuery.Create(Self);
  Q.DatabaseConnection := Database1;  // Umesto DatabaseName
  Q.SQL.Text := 'SELECT * FROM KUPCI WHERE GRAD = :GRAD';
  Q.Params.ParamByName('GRAD').AsString := Grad;
  Q.Open;
  Result := Q;
end;
```

---

## Primer 5: Knjiženje dokumenta (realističan scenario)

**PRE (BDE)**:

```pascal
procedure TFormFakture.KnjiziFakturu(FakturaID: Integer);
var
  Stanje: Currency;
begin
  with Database1 do
  begin
    StartTransaction;
    try
      // 1. Dohvati stavke fakture
      QueryStavke.SQL.Text := 
        'SELECT PROIZVOD_ID, KOLICINA, CENA FROM FAKTURA_STAVKE ' +
        'WHERE FAKTURA_ID = :ID';
      QueryStavke.Params.ParamByName('ID').AsInteger := FakturaID;
      QueryStavke.Open;
      
      // 2. Ažuriraj zalihe za svaku stavku
      while not QueryStavke.Eof do
      begin
        QueryUpdate.SQL.Text := 
          'UPDATE PROIZVODI SET ZALIHA = ZALIHA - :KOLICINA ' +
          'WHERE ID = :PROIZVOD_ID';
        QueryUpdate.Params.ParamByName('KOLICINA').AsFloat := 
          QueryStavke.FieldByName('KOLICINA').AsFloat;
        QueryUpdate.Params.ParamByName('PROIZVOD_ID').AsInteger := 
          QueryStavke.FieldByName('PROIZVOD_ID').AsInteger;
        QueryUpdate.ExecSQL;
        
        QueryStavke.Next;
      end;
      
      // 3. Pozovi proceduru za knjiženje
      StoredProcKnjizi.StoredProcName := 'KNJIZI_FAKTURU';
      StoredProcKnjizi.Params.ParamByName('FAKTURA_ID').AsInteger := FakturaID;
      StoredProcKnjizi.Params.ParamByName('KORISNIK').AsString := CurrentUser;
      StoredProcKnjizi.ExecProc;
      
      Stanje := StoredProcKnjizi.Params.ParamByName('NOVO_STANJE').AsCurrency;
      
      // 4. Označi fakturu kao knjiženu
      QueryUpdate.SQL.Text := 
        'UPDATE FAKTURE SET KNJIZENA = 1, DATUM_KNJIZENJA = :DATUM ' +
        'WHERE ID = :ID';
      QueryUpdate.Params.ParamByName('DATUM').AsDateTime := Now;
      QueryUpdate.Params.ParamByName('ID').AsInteger := FakturaID;
      QueryUpdate.ExecSQL;
      
      Commit;
      ShowMessage('Faktura knjižena. Novo stanje: ' + CurrToStr(Stanje));
      
    except
      on E: Exception do
      begin
        Rollback;
        raise Exception.Create('Greška pri knjiženju: ' + E.Message);
      end;
    end;
  end;
end;
```

**POSLE (Wrapper)**:

```pascal
procedure TFormFakture.KnjiziFakturu(FakturaID: Integer);
var
  Stanje: Currency;
begin
  // IDENTIČAN KOD! Ni jedna linija se ne menja!
  with Database1 do
  begin
    StartTransaction;
    try
      QueryStavke.SQL.Text := 
        'SELECT PROIZVOD_ID, KOLICINA, CENA FROM FAKTURA_STAVKE ' +
        'WHERE FAKTURA_ID = :ID';
      QueryStavke.Params.ParamByName('ID').AsInteger := FakturaID;
      QueryStavke.Open;
      
      while not QueryStavke.Eof do
      begin
        QueryUpdate.SQL.Text := 
          'UPDATE PROIZVODI SET ZALIHA = ZALIHA - :KOLICINA ' +
          'WHERE ID = :PROIZVOD_ID';
        QueryUpdate.Params.ParamByName('KOLICINA').AsFloat := 
          QueryStavke.FieldByName('KOLICINA').AsFloat;
        QueryUpdate.Params.ParamByName('PROIZVOD_ID').AsInteger := 
          QueryStavke.FieldByName('PROIZVOD_ID').AsInteger;
        QueryUpdate.ExecSQL;
        
        QueryStavke.Next;
      end;
      
      StoredProcKnjizi.StoredProcName := 'KNJIZI_FAKTURU';
      StoredProcKnjizi.Params.ParamByName('FAKTURA_ID').AsInteger := FakturaID;
      StoredProcKnjizi.Params.ParamByName('KORISNIK').AsString := CurrentUser;
      StoredProcKnjizi.ExecProc;
      
      Stanje := StoredProcKnjizi.Params.ParamByName('NOVO_STANJE').AsCurrency;
      
      QueryUpdate.SQL.Text := 
        'UPDATE FAKTURE SET KNJIZENA = 1, DATUM_KNJIZENJA = :DATUM ' +
        'WHERE ID = :ID';
      QueryUpdate.Params.ParamByName('DATUM').AsDateTime := Now;
      QueryUpdate.Params.ParamByName('ID').AsInteger := FakturaID;
      QueryUpdate.ExecSQL;
      
      Commit;
      ShowMessage('Faktura knjižena. Novo stanje: ' + CurrToStr(Stanje));
      
    except
      on E: Exception do
      begin
        Rollback;
        raise Exception.Create('Greška pri knjiženju: ' + E.Message);
      end;
    end;
  end;
end;
```

**Jedine izmene u celoj formi:**

```pascal
// Deklaracije tipova:
Database1: TBDEFireDACConnection;
QueryStavke: TBDEFireDACQuery;
QueryUpdate: TBDEFireDACQuery;
StoredProcKnjizi: TBDEFireDACStoredProc;
```

---

## Zaključak primera

### Šta se menja?

**SAMO OVO:**

1. `uses` - dodaj `BDEFireDACBridge`
2. Deklaracije tipova:
   - `TDatabase` → `TBDEFireDACConnection`
   - `TQuery` → `TBDEFireDACQuery`
   - `TStoredProc` → `TBDEFireDACStoredProc`

### Šta OSTAJE ISTO?

**SVE OSTALO:**

- SQL upiti
- Parametri (`:PARAM`)
- Transakcije (StartTransaction, Commit, Rollback)
- Dataset navigacija (First, Next, Eof, FieldByName)
- Stored procedure pozivi
- Event handleri (OnCreate, OnClick)
- Biznis logika

---

## Masovna zamena - Bash skripta

```bash
#!/bin/bash

# Backup projekta
tar -czf backup_$(date +%Y%m%d_%H%M%S).tar.gz .

# Zamena u .pas fajlovima
find . -name "*.pas" -type f -exec sed -i \
  -e 's/: TDatabase/: TBDEFireDACConnection/g' \
  -e 's/: TQuery/: TBDEFireDACQuery/g' \
  -e 's/: TStoredProc/: TBDEFireDACStoredProc/g' \
  -e 's/: TTable/: TBDEFireDACTable/g' \
  {} \;

# Zamena u .dfm fajlovima
find . -name "*.dfm" -type f -exec sed -i \
  -e 's/object \(.*\): TDatabase/object \1: TBDEFireDACConnection/g' \
  -e 's/object \(.*\): TQuery/object \1: TBDEFireDACQuery/g' \
  -e 's/object \(.*\): TStoredProc/object \1: TBDEFireDACStoredProc/g' \
  {} \;

echo "Zamena završena! Proveri izmene i testir aj!"
```

---

**Napomena:** Ovi primeri pokazuju da je migracija zaista samo zamena tipova, bez menjanja logike!
