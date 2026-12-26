//-----------------------------------------------------------------------------------
//  DesignKit Package © 2026 by Alexander Tverskoy
//  Licensed under the MIT License
//  You may obtain a copy of the License at https://opensource.org/licenses/MIT
//-----------------------------------------------------------------------------------

unit LocalizeMenu;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Menus, Localize;

type
  { One package whose unit resourcestrings should be translated }
  TLocalizePackage = class(TCollectionItem)
  private
    FPackageName: string;
    FUnits: TStrings;
    procedure SetUnits(AValue: TStrings);
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;
  published
    { Package resource prefix, e.g. 'checkupdates' }
    property PackageName: string read FPackageName write FPackageName;
    { Unit names whose resourcestrings are translated, e.g. ['CheckUpdates'] }
    property Units: TStrings read FUnits write SetUnits;
  end;

  TLocalizePackages = class(TCollection)
  private
    function GetItem(Index: integer): TLocalizePackage;
    procedure SetItem(Index: integer; AValue: TLocalizePackage);
  public
    constructor Create;
    function Add: TLocalizePackage;
    property Items[Index: integer]: TLocalizePackage read GetItem write SetItem; default;
  end;

  { Fired after a language has been applied; update host UI here }
  TLocalizeLanguageChangedEvent = procedure(Sender: TObject; const ALangCode: string) of object;

  { Visual non-window component that builds a language submenu, applies the
    selected translation to the whole application and to package resourcestrings }
  TLocalizeMenu = class(TComponent)
  private
    FAppName: string;
    FAutoDetect: boolean;
    FCurrentLanguage: string;
    FCustomPoFile: string;
    FLanguages: TStrings;
    FPackages: TLocalizePackages;
    FParentMenu: TMenuItem;
    FOnLanguageChanged: TLocalizeLanguageChangedEvent;
    FApplied: boolean;
    procedure SetLanguages(AValue: TStrings);
    procedure SetPackages(AValue: TLocalizePackages);
    procedure SetParentMenu(AValue: TMenuItem);
    procedure SetCurrentLanguage(const AValue: string);
    procedure SetCustomPoFile(const AValue: string);
    procedure SetAppName(const AValue: string);
    procedure MenuItemClick(Sender: TObject);
    procedure BuildMenu;
    procedure UpdateChecked;
    procedure DoApply;
  protected
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Re-apply the current language; called automatically on Loaded and on
      property changes }
    procedure Apply;
    { Switch to a new language, clear any custom PO and apply it }
    procedure SetLanguage(const ALangCode: string);
  published
    { Application name used for PO resource lookup, matches APP_NAME }
    property AppName: string read FAppName write SetAppName;
    { Host-created TMenuItem that receives language items as children }
    property ParentMenu: TMenuItem read FParentMenu write SetParentMenu;
    { Language list, one entry per line as 'code=NativeName' }
    property Languages: TStrings read FLanguages write SetLanguages;
    { Packages whose resourcestrings should be translated with each language }
    property Packages: TLocalizePackages read FPackages write SetPackages;
    { Currently selected language code }
    property CurrentLanguage: string read FCurrentLanguage write SetCurrentLanguage;
    { Path to a custom PO file; when set, it replaces the package resource }
    property CustomPoFile: string read FCustomPoFile write SetCustomPoFile;
    { Fill CurrentLanguage from the OS on first load if empty }
    property AutoDetect: boolean read FAutoDetect write FAutoDetect default True;
    { Fired after each successful language change }
    property OnLanguageChanged: TLocalizeLanguageChangedEvent read FOnLanguageChanged write FOnLanguageChanged;
  end;

implementation

const
  DefaultLanguages: array[0..27] of string = (
    'ar=العربية',
    'be=Беларуская',
    'bg=Български',
    'zh=中文',
    'cs=Čeština',
    'da=Dansk',
    'nl=Nederlands',
    'en=English',
    'fi=Suomi',
    'fr=Français',
    'de=Deutsch',
    'el=Ελληνικά',
    'he=עברית',
    'hi=हिन्दी',
    'id=Bahasa Indonesia',
    'it=Italiano',
    'ja=日本語',
    'ko=한국어',
    'pl=Polski',
    'pt=Português',
    'pt-BR=Português (Brasil)',
    'ro=Română',
    'ru=Русский',
    'es=Español',
    'sv=Svenska',
    'tr=Türkçe',
    'uk=Українська',
    'vi=Tiếng Việt'
    );

  { TLocalizePackage }

constructor TLocalizePackage.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FUnits := TStringList.Create;
end;

destructor TLocalizePackage.Destroy;
begin
  FUnits.Free;
  inherited Destroy;
end;

procedure TLocalizePackage.SetUnits(AValue: TStrings);
begin
  FUnits.Assign(AValue);
end;

procedure TLocalizePackage.Assign(Source: TPersistent);
begin
  if Source is TLocalizePackage then
  begin
    FPackageName := TLocalizePackage(Source).FPackageName;
    FUnits.Assign(TLocalizePackage(Source).FUnits);
  end
  else
    inherited Assign(Source);
end;

{ TLocalizePackages }

constructor TLocalizePackages.Create;
begin
  inherited Create(TLocalizePackage);
end;

function TLocalizePackages.Add: TLocalizePackage;
begin
  Result := TLocalizePackage(inherited Add);
end;

function TLocalizePackages.GetItem(Index: integer): TLocalizePackage;
begin
  Result := TLocalizePackage(inherited Items[Index]);
end;

procedure TLocalizePackages.SetItem(Index: integer; AValue: TLocalizePackage);
begin
  inherited Items[Index] := AValue;
end;

{ TLocalizeMenu }

constructor TLocalizeMenu.Create(AOwner: TComponent);
var
  i: integer;
begin
  inherited Create(AOwner);
  FAutoDetect := True;
  FLanguages := TStringList.Create;
  FLanguages.NameValueSeparator := '=';
  for i := Low(DefaultLanguages) to High(DefaultLanguages) do
    FLanguages.Add(DefaultLanguages[i]);
  FPackages := TLocalizePackages.Create;
end;

destructor TLocalizeMenu.Destroy;
begin
  FPackages.Free;
  FLanguages.Free;
  inherited Destroy;
end;

procedure TLocalizeMenu.SetLanguages(AValue: TStrings);
begin
  FLanguages.Assign(AValue);
  FLanguages.NameValueSeparator := '=';
  if FApplied then
    BuildMenu;
end;

procedure TLocalizeMenu.SetPackages(AValue: TLocalizePackages);
begin
  FPackages.Assign(AValue);
end;

procedure TLocalizeMenu.SetParentMenu(AValue: TMenuItem);
begin
  if FParentMenu = AValue then Exit;
  if FParentMenu <> nil then
    FParentMenu.RemoveFreeNotification(Self);
  FParentMenu := AValue;
  if FParentMenu <> nil then
    FParentMenu.FreeNotification(Self);
end;

procedure TLocalizeMenu.SetCurrentLanguage(const AValue: string);
begin
  if FCurrentLanguage = AValue then Exit;
  FCurrentLanguage := AValue;

  // Do not change the global language in the IDE designer
  if csDesigning in ComponentState then Exit;

  Localize.Language := AValue; // Keep the global in sync
  if FApplied then
    DoApply;
end;

procedure TLocalizeMenu.SetCustomPoFile(const AValue: string);
begin
  if FCustomPoFile = AValue then Exit;
  FCustomPoFile := AValue;
  if FApplied then
    DoApply;
end;

procedure TLocalizeMenu.SetAppName(const AValue: string);
begin
  if FAppName = AValue then Exit;
  FAppName := AValue;
  if FApplied then
    DoApply;
end;

procedure TLocalizeMenu.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FParentMenu) then
    FParentMenu := nil;
end;

procedure TLocalizeMenu.Loaded;
begin
  inherited Loaded;

  // Do not resolve or apply the language in the IDE designer
  if csDesigning in ComponentState then Exit;

  // Respect a language already chosen by the host (lpr or settings loader)
  if FCurrentLanguage = '' then
    FCurrentLanguage := Localize.Language;

  // Resolve initial language when the host has not set one explicitly
  if FCurrentLanguage = '' then
  begin
    if FAutoDetect then
      FCurrentLanguage := TLocalize.GetOSLanguage
    else
      FCurrentLanguage := TLocalize.DEFAULT_LANG;
  end;

  // Fall back to default when the resolved code is not in the configured list
  if (FCurrentLanguage <> '') and (FLanguages.IndexOfName(FCurrentLanguage) < 0) then
    FCurrentLanguage := TLocalize.DEFAULT_LANG;

  BuildMenu;
  // Mark applied so later property changes (e.g. AppName set in FormCreate)
  // re-trigger DoApply even if the first call exited early due to empty AppName
  FApplied := True;
  DoApply;
end;

procedure TLocalizeMenu.BuildMenu;
var
  i: integer;
  Item: TMenuItem;
  Line: string;
  Code: string;
  NativeName: string;
  EqPos: integer;
begin
  // Do not build the menu in the IDE designer
  if csDesigning in ComponentState then Exit;

  if FParentMenu = nil then Exit;
  FParentMenu.Clear;
  for i := 0 to FLanguages.Count - 1 do
  begin
    Line := FLanguages[i];
    EqPos := Pos('=', Line);
    if EqPos <= 1 then Continue;
    Code := Copy(Line, 1, EqPos - 1);
    NativeName := Copy(Line, EqPos + 1, MaxInt);
    if (Code = '') or (NativeName = '') then Continue;
    Item := TMenuItem.Create(FParentMenu);
    Item.Caption := NativeName;
    Item.Tag := i; // Index in Languages, used to look up the code
    Item.AutoCheck := False; // Manage checkmark via UpdateChecked only
    Item.OnClick := @MenuItemClick;
    FParentMenu.Add(Item);
  end;
end;

procedure TLocalizeMenu.UpdateChecked;
var
  i: integer;
  Idx: integer;
  ItemCode: string;
begin
  if FParentMenu = nil then Exit;
  for i := 0 to FParentMenu.Count - 1 do
  begin
    Idx := FParentMenu.Items[i].Tag;
    ItemCode := '';
    if (Idx >= 0) and (Idx < FLanguages.Count) then
      ItemCode := FLanguages.Names[Idx];
    FParentMenu.Items[i].Checked :=
      (FCustomPoFile = '') and (ItemCode <> '') and (ItemCode = FCurrentLanguage);
  end;
end;

procedure TLocalizeMenu.MenuItemClick(Sender: TObject);
var
  Item: TMenuItem;
  Idx: integer;
  Code: string;
begin
  if not (Sender is TMenuItem) then Exit;
  Item := TMenuItem(Sender);
  Idx := Item.Tag;
  if (Idx < 0) or (Idx >= FLanguages.Count) then Exit;
  Code := FLanguages.Names[Idx];
  if Code = '' then Exit;
  // Explicit language choice overrides any custom PO
  FCustomPoFile := '';
  SetCurrentLanguage(Code);
end;

procedure TLocalizeMenu.DoApply;
var
  PoText: string = '';
  UnitArr: array of string = nil;
  Pkg: TLocalizePackage;
  i: integer;
  j: integer;
begin
  // Nothing to translate yet; AppName may be assigned later by the host
  if FAppName = '' then Exit;

  // Reset to default first so untranslated entries do not leak from
  // the previous language into the new one
  Localize.Language := TLocalize.DEFAULT_LANG;
  Localize.CustomPoFile := '';
  TLocalize.ApplicationTranslate(FAppName, TLocalize.DEFAULT_LANG);

  // Custom PO file takes precedence over the built-in language resource
  if FCustomPoFile <> '' then
    PoText := TLocalize.LoadCustomPoFile(FCustomPoFile);

  Localize.Language := FCurrentLanguage;
  Localize.CustomPoFile := FCustomPoFile;
  if not TLocalize.ApplicationTranslate(FAppName, FCurrentLanguage, nil, PoText) then
    Localize.Language := TLocalize.DEFAULT_LANG;

  // Translate resourcestrings of every configured package
  for i := 0 to FPackages.Count - 1 do
  begin
    Pkg := FPackages[i];
    if (Pkg.PackageName = '') or (Pkg.Units.Count = 0) then Continue;
    SetLength(UnitArr, Pkg.Units.Count);
    for j := 0 to Pkg.Units.Count - 1 do
      UnitArr[j] := Pkg.Units[j];
    TLocalize.UpdatePackageTranslations(
      FAppName, Pkg.PackageName, Localize.Language, UnitArr);
  end;

  UpdateChecked;
  FApplied := True;

  if Assigned(FOnLanguageChanged) then
    FOnLanguageChanged(Self, Localize.Language);
end;

procedure TLocalizeMenu.Apply;
begin
  DoApply;
end;

procedure TLocalizeMenu.SetLanguage(const ALangCode: string);
begin
  // Explicit language switch drops any custom PO
  FCustomPoFile := '';
  SetCurrentLanguage(ALangCode);
end;

end.
