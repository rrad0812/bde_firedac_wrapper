unit BDEFireDACBridge;

{
  BDE-FireDAC kompatibilni sloj (Bridge/Wrapper pattern)
  
  Cilj: Omogućiti postojećem BDE kodu da radi sa FireDAC bez izmena.
  
  Komponente:
  - TBDEFireDACConnection: Zamena za TDatabase
  - TBDEFireDACQuery: Zamena za TQuery  
  - TBDEFireDACStoredProc: Zamena za TStoredProc
  - TBDEFireDACTable: Zamena za TTable
}

interface

uses
  System.SysUtils, System.Classes, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, 
  FireDAC.UI.Intf, FireDAC.Phys.Intf, FireDAC.Stan.Def, 
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Phys, 
  FireDAC.Phys.IB, FireDAC.Phys.IBDef, FireDAC.VCLUI.Wait,
  FireDAC.Stan.Param, FireDAC.DatS, FireDAC.DApt.Intf, 
  FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Comp.Client;

type
  { TBDEFireDACConnection - Zamena za TDatabase }
  TBDEFireDACConnection = class(TComponent)
  private
    FFDConnection: TFDConnection;
    FDatabaseName: string;
    FConnected: Boolean;
    FAliasName: string;
    FParams: TStrings;
    
    function GetConnected: Boolean;
    procedure SetConnected(Value: Boolean);
    procedure SetDatabaseName(const Value: string);
    procedure SetParams(Value: TStrings);
    
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    
    procedure Open;
    procedure Close;
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
    
    { Pristup internom FireDAC connection-u (za napredne slučajeve) }
    property InternalConnection: TFDConnection read FFDConnection;
    
  published
    property DatabaseName: string read FDatabaseName write SetDatabaseName;
    property AliasName: string read FAliasName write FAliasName;
    property Connected: Boolean read GetConnected write SetConnected;
    property Params: TStrings read FParams write SetParams;
  end;

  { TBDEFireDACQuery - Zamena za TQuery }
  TBDEFireDACQuery = class(TDataSet)
  private
    FFDQuery: TFDQuery;
    FConnection: TBDEFireDACConnection;
    FSQL: TStrings;
    FRequestLive: Boolean;
    
    procedure SetConnection(Value: TBDEFireDACConnection);
    procedure SetSQL(Value: TStrings);
    function GetParams: TFDParams;
    function GetRowsAffected: Integer;
    
  protected
    { Override TDataSet metoda }
    procedure OpenCursor(InfoQuery: Boolean); override;
    procedure InternalOpen; override;
    procedure InternalClose; override;
    function GetCanModify: Boolean; override;
    
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    
    procedure ExecSQL;
    procedure Prepare;
    procedure UnPrepare;
    
    property Params: TFDParams read GetParams;
    property RowsAffected: Integer read GetRowsAffected;
    
    { Pristup internom FireDAC query-u }
    property InternalQuery: TFDQuery read FFDQuery;
    
  published
    property DatabaseConnection: TBDEFireDACConnection read FConnection write SetConnection;
    property SQL: TStrings read FSQL write SetSQL;
    property RequestLive: Boolean read FRequestLive write FRequestLive default False;
    
    { Nasleđena TDataSet svojstva }
    property Active;
    property AfterOpen;
    property BeforeOpen;
    property AfterClose;
    property BeforeClose;
  end;

  { TBDEFireDACStoredProc - Zamena za TStoredProc }
  TBDEFireDACStoredProc = class(TDataSet)
  private
    FFDStoredProc: TFDStoredProc;
    FConnection: TBDEFireDACConnection;
    FStoredProcName: string;
    
    procedure SetConnection(Value: TBDEFireDACConnection);
    procedure SetStoredProcName(const Value: string);
    function GetParams: TFDParams;
    
  protected
    procedure InternalOpen; override;
    procedure InternalClose; override;
    
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    
    procedure ExecProc;
    procedure Prepare;
    procedure UnPrepare;
    
    property Params: TFDParams read GetParams;
    property InternalStoredProc: TFDStoredProc read FFDStoredProc;
    
  published
    property DatabaseConnection: TBDEFireDACConnection read FConnection write SetConnection;
    property StoredProcName: string read FStoredProcName write SetStoredProcName;
    
    property Active;
    property AfterOpen;
    property BeforeOpen;
  end;

  { TBDEFireDACTable - Zamena za TTable }
  TBDEFireDACTable = class(TDataSet)
  private
    FFDTable: TFDTable;
    FConnection: TBDEFireDACConnection;
    FTableName: string;
    FIndexName: string;
    
    procedure SetConnection(Value: TBDEFireDACConnection);
    procedure SetTableName(const Value: string);
    procedure SetIndexName(const Value: string);
    
  protected
    procedure InternalOpen; override;
    procedure InternalClose; override;
    
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    
    property InternalTable: TFDTable read FFDTable;
    
  published
    property DatabaseConnection: TBDEFireDACConnection read FConnection write SetConnection;
    property TableName: string read FTableName write SetTableName;
    property IndexName: string read FIndexName write SetIndexName;
    
    property Active;
  end;

implementation

{ TBDEFireDACConnection }

constructor TBDEFireDACConnection.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FFDConnection := TFDConnection.Create(nil);
  FParams := TStringList.Create;
  FConnected := False;
end;

destructor TBDEFireDACConnection.Destroy;
begin
  Close;
  FFDConnection.Free;
  FParams.Free;
  inherited;
end;

function TBDEFireDACConnection.GetConnected: Boolean;
begin
  Result := FFDConnection.Connected;
end;

procedure TBDEFireDACConnection.SetConnected(Value: Boolean);
begin
  if Value then
    Open
  else
    Close;
end;

procedure TBDEFireDACConnection.SetDatabaseName(const Value: string);
begin
  FDatabaseName := Value;
  FFDConnection.Params.Database := Value;
end;

procedure TBDEFireDACConnection.SetParams(Value: TStrings);
begin
  FParams.Assign(Value);
  // Mapiranje BDE parametara na FireDAC
  FFDConnection.Params.Assign(Value);
end;

procedure TBDEFireDACConnection.Open;
begin
  if not FFDConnection.Connected then
  begin
    // Podrazumevana konfiguracija za Firebird
    FFDConnection.DriverName := 'IB';
    FFDConnection.Params.Database := FDatabaseName;
    
    // Ako ima dodatnih parametara
    if FParams.Count > 0 then
      FFDConnection.Params.AddStrings(FParams);
      
    FFDConnection.Connected := True;
    FConnected := True;
  end;
end;

procedure TBDEFireDACConnection.Close;
begin
  if FFDConnection.Connected then
  begin
    FFDConnection.Connected := False;
    FConnected := False;
  end;
end;

procedure TBDEFireDACConnection.StartTransaction;
begin
  FFDConnection.StartTransaction;
end;

procedure TBDEFireDACConnection.Commit;
begin
  FFDConnection.Commit;
end;

procedure TBDEFireDACConnection.Rollback;
begin
  FFDConnection.Rollback;
end;

{ TBDEFireDACQuery }

constructor TBDEFireDACQuery.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FFDQuery := TFDQuery.Create(nil);
  FSQL := TStringList.Create;
  TStringList(FSQL).OnChange := procedure(Sender: TObject)
    begin
      FFDQuery.SQL.Assign(FSQL);
    end;
  FRequestLive := False;
end;

destructor TBDEFireDACQuery.Destroy;
begin
  Close;
  FFDQuery.Free;
  FSQL.Free;
  inherited;
end;

procedure TBDEFireDACQuery.SetConnection(Value: TBDEFireDACConnection);
begin
  FConnection := Value;
  if Assigned(FConnection) then
    FFDQuery.Connection := FConnection.InternalConnection;
end;

procedure TBDEFireDACQuery.SetSQL(Value: TStrings);
begin
  FSQL.Assign(Value);
  FFDQuery.SQL.Assign(Value);
end;

function TBDEFireDACQuery.GetParams: TFDParams;
begin
  Result := FFDQuery.Params;
end;

function TBDEFireDACQuery.GetRowsAffected: Integer;
begin
  Result := FFDQuery.RowsAffected;
end;

procedure TBDEFireDACQuery.OpenCursor(InfoQuery: Boolean);
begin
  FFDQuery.Open;
  inherited;
end;

procedure TBDEFireDACQuery.InternalOpen;
begin
  // FireDAC već otvoren kroz OpenCursor
end;

procedure TBDEFireDACQuery.InternalClose;
begin
  FFDQuery.Close;
end;

function TBDEFireDACQuery.GetCanModify: Boolean;
begin
  Result := FRequestLive and FFDQuery.CanModify;
end;

procedure TBDEFireDACQuery.ExecSQL;
begin
  FFDQuery.ExecSQL;
end;

procedure TBDEFireDACQuery.Prepare;
begin
  FFDQuery.Prepare;
end;

procedure TBDEFireDACQuery.UnPrepare;
begin
  FFDQuery.Unprepare;
end;

{ TBDEFireDACStoredProc }

constructor TBDEFireDACStoredProc.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FFDStoredProc := TFDStoredProc.Create(nil);
end;

destructor TBDEFireDACStoredProc.Destroy;
begin
  Close;
  FFDStoredProc.Free;
  inherited;
end;

procedure TBDEFireDACStoredProc.SetConnection(Value: TBDEFireDACConnection);
begin
  FConnection := Value;
  if Assigned(FConnection) then
    FFDStoredProc.Connection := FConnection.InternalConnection;
end;

procedure TBDEFireDACStoredProc.SetStoredProcName(const Value: string);
begin
  FStoredProcName := Value;
  FFDStoredProc.StoredProcName := Value;
end;

function TBDEFireDACStoredProc.GetParams: TFDParams;
begin
  Result := FFDStoredProc.Params;
end;

procedure TBDEFireDACStoredProc.InternalOpen;
begin
  FFDStoredProc.Open;
end;

procedure TBDEFireDACStoredProc.InternalClose;
begin
  FFDStoredProc.Close;
end;

procedure TBDEFireDACStoredProc.ExecProc;
begin
  FFDStoredProc.ExecProc;
end;

procedure TBDEFireDACStoredProc.Prepare;
begin
  FFDStoredProc.Prepare;
end;

procedure TBDEFireDACStoredProc.UnPrepare;
begin
  FFDStoredProc.Unprepare;
end;

{ TBDEFireDACTable }

constructor TBDEFireDACTable.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FFDTable := TFDTable.Create(nil);
end;

destructor TBDEFireDACTable.Destroy;
begin
  Close;
  FFDTable.Free;
  inherited;
end;

procedure TBDEFireDACTable.SetConnection(Value: TBDEFireDACConnection);
begin
  FConnection := Value;
  if Assigned(FConnection) then
    FFDTable.Connection := FConnection.InternalConnection;
end;

procedure TBDEFireDACTable.SetTableName(const Value: string);
begin
  FTableName := Value;
  FFDTable.TableName := Value;
end;

procedure TBDEFireDACTable.SetIndexName(const Value: string);
begin
  FIndexName := Value;
  FFDTable.IndexName := Value;
end;

procedure TBDEFireDACTable.InternalOpen;
begin
  FFDTable.Open;
end;

procedure TBDEFireDACTable.InternalClose;
begin
  FFDTable.Close;
end;

end.
