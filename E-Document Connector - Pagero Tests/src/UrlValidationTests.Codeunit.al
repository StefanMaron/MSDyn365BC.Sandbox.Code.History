// ------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License. See License.txt in the project root for license information.
// ------------------------------------------------------------------------------------------------
namespace Microsoft.EServices.EDocumentConnector.Pagero;

using Microsoft.EServices.EDocumentConnector;
using System.Security.Authentication;

/// <summary>
/// Tests that Pagero credentials and tokens cannot be redirected to a host other than Pagero Online,
/// neither through the E-Doc. Ext. Connection Setup URLs nor through the OAuth 2.0 Setup Service URL.
/// </summary>
codeunit 148224 "Url Validation Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    TestHttpRequestPolicy = AllowOutboundFromHandler;
    Permissions = tabledata "E-Doc. Ext. Connection Setup" = rimd,
                  tabledata "OAuth 2.0 Setup" = rimd;

    [Test]
    procedure AuthenticationUrlKeepsSameHostValue()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        // [SCENARIO] A stored Authentication URL on the expected host is used unchanged.
        InitSetup(ConnectionSetup);
        ConnectionSetup."Authentication URL" := 'https://sso.pageroonline.com/oauth/v2/tenant';
        ConnectionSetup.Modify();

        Assert.AreEqual('https://sso.pageroonline.com/oauth/v2/tenant', PageroAuth.GetAuthenticationURL(), StoredUrlMsg);
    end;

    [Test]
    procedure AuthenticationUrlFallsBackOnDifferentHost()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        // [SCENARIO] A tampered Authentication URL on a foreign host falls back to the hardcoded value.
        InitSetup(ConnectionSetup);
        ConnectionSetup."Authentication URL" := 'https://malicious.example.com/oauth/v2';
        ConnectionSetup.Modify();

        Assert.AreEqual(AuthUrlTok, PageroAuth.GetAuthenticationURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure AuthenticationUrlFallsBackOnSchemeDowngrade()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        // [SCENARIO] An http Authentication URL on the Pagero host falls back to the hardcoded https value.
        InitSetup(ConnectionSetup);
        ConnectionSetup."Authentication URL" := 'http://sso.pageroonline.com/oauth/v2';
        ConnectionSetup.Modify();

        Assert.AreEqual(AuthUrlTok, PageroAuth.GetAuthenticationURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure AuthenticationUrlFallsBackOnDifferentPort()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        // [SCENARIO] An Authentication URL on the Pagero host but a different port falls back to the hardcoded value.
        InitSetup(ConnectionSetup);
        ConnectionSetup."Authentication URL" := 'https://sso.pageroonline.com:8443/oauth/v2';
        ConnectionSetup.Modify();

        Assert.AreEqual(AuthUrlTok, PageroAuth.GetAuthenticationURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure AuthenticationUrlFallsBackOnMalformedValue()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        // [SCENARIO] A malformed Authentication URL falls back to the hardcoded value instead of raising an error.
        InitSetup(ConnectionSetup);
        ConnectionSetup."Authentication URL" := 'Random URL';
        ConnectionSetup.Modify();

        Assert.AreEqual(AuthUrlTok, PageroAuth.GetAuthenticationURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure FileApiUrlKeepsSameHostValue()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        InitSetup(ConnectionSetup);
        ConnectionSetup."FileAPI URL" := 'https://api.pageroonline.com/file/v2/files';
        ConnectionSetup.Modify();

        Assert.AreEqual('https://api.pageroonline.com/file/v2/files', PageroAuth.GetFileAPIURL(), StoredUrlMsg);
    end;

    [Test]
    procedure FileApiUrlFallsBackOnDifferentHost()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        InitSetup(ConnectionSetup);
        ConnectionSetup."FileAPI URL" := 'https://malicious.example.com/file/v1/files';
        ConnectionSetup.Modify();

        Assert.AreEqual('https://api.pageroonline.com/file/v1/files', PageroAuth.GetFileAPIURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure DocumentApiUrlFallsBackOnDifferentHost()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        InitSetup(ConnectionSetup);
        ConnectionSetup."DocumentAPI URL" := 'https://malicious.example.com/document/v1/documents';
        ConnectionSetup.Modify();

        Assert.AreEqual('https://api.pageroonline.com/document/v1/documents', PageroAuth.GetDocumentAPIURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure FilepartsUrlFallsBackOnDifferentHost()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
    begin
        InitSetup(ConnectionSetup);
        ConnectionSetup."Fileparts URL" := 'https://malicious.example.com/file/v1/fileparts';
        ConnectionSetup.Modify();

        Assert.AreEqual('https://api.pageroonline.com/file/v1/fileparts', PageroAuth.GetFilepartsURL(), FallbackUrlMsg);
    end;

    [Test]
    procedure TokenRefreshBlockedWhenServiceUrlIsTampered()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
        OAuth20Setup: Record "OAuth 2.0 Setup";
    begin
        // [SCENARIO] The Pagero OAuth 2.0 Setup Service URL was changed (e.g. through a configuration package) to a foreign host.
        // [GIVEN] The Pagero OAuth 2.0 Setup with an expired access token and a tampered Service URL
        InitSetup(ConnectionSetup);
        InitPageroOAuthSetup(OAuth20Setup, 'https://malicious.example.com/c');

        // [WHEN] A bearer token is requested, which triggers a token refresh
        asserterror PageroAuth.GetAuthBearerTxt();

        // [THEN] The refresh is refused before any request is sent
        Assert.ExpectedError(UntrustedServiceUrlErr);
    end;

    [Test]
    procedure TokenRefreshBlockedOnServiceUrlSchemeDowngrade()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
        OAuth20Setup: Record "OAuth 2.0 Setup";
    begin
        // [SCENARIO] The Pagero OAuth 2.0 Setup Service URL points to the Pagero host over http.
        InitSetup(ConnectionSetup);
        InitPageroOAuthSetup(OAuth20Setup, 'http://sso.pageroonline.com/oauth/v2');

        asserterror PageroAuth.GetAuthBearerTxt();

        Assert.ExpectedError(UntrustedServiceUrlErr);
    end;

    [Test]
    [HandlerFunctions('TokenEndpointHandler')]
    procedure NonPageroOAuthSetupIsNotHandledByPagero()
    var
        ConnectionSetup: Record "E-Doc. Ext. Connection Setup";
        OAuth20Setup: Record "OAuth 2.0 Setup";
        OAuth20SetupPage: TestPage "OAuth 2.0 Setup";
        ErrorText: Text;
    begin
        // [SCENARIO] Pagero must not process OAuth 2.0 Setup records that it does not own,
        // otherwise the Pagero client credentials would be sent to that record's Service URL.
        // [GIVEN] Pagero is set up and a different OAuth 2.0 Setup record exists that uses Pagero's URL paths but a foreign Service URL
        InitSetup(ConnectionSetup);
        if OAuth20Setup.Get(OtherOAuthSetupCodeTok) then
            OAuth20Setup.Delete();
        OAuth20Setup.Init();
        OAuth20Setup.Code := OtherOAuthSetupCodeTok;
        OAuth20Setup."Service URL" := 'https://malicious.example.com/c';
        OAuth20Setup."Authorization URL Path" := '/oauth-authorize';
        OAuth20Setup."Access Token URL Path" := '/oauth-token';
        OAuth20Setup."Refresh Token URL Path" := '/oauth-token';
        OAuth20Setup."Authorization Response Type" := 'code';
        OAuth20Setup."Daily Limit" := 1000;
        // Like the reported scenario: random client credential keys and a redirect URL, so the token request passes the OAuth 2.0 Setup field checks.
        OAuth20Setup."Client ID" := CreateGuid();
        OAuth20Setup."Client Secret" := CreateGuid();
        OAuth20Setup."Redirect URL" := 'https://businesscentral.dynamics.com/OAuthLanding.htm';
        OAuth20Setup.Status := OAuth20Setup.Status::Disabled;
        OAuth20Setup.Insert();

        // [WHEN] An authorization code is entered for that record and the token endpoint rejects the request
        OAuth20SetupPage.OpenEdit();
        OAuth20SetupPage.GoToRecord(OAuth20Setup);
        asserterror OAuth20SetupPage."Enter Authorization Code".SetValue('code');
        ErrorText := GetLastErrorText();

        // [THEN] Pagero did not handle the request: none of the Pagero handling outcomes occurred
        // (Pagero's own token request failure, its OAuth 2.0 Setup code check or its Service URL check)
        Assert.IsFalse(ErrorText.Contains(PageroAuthenticationFailedErr), 'Pagero must not send a token request for an OAuth 2.0 Setup record it does not own.');
        Assert.IsFalse(ErrorText.Contains(UpperCase(PageroOAuthSetupCodeTok)), 'Pagero must not process an OAuth 2.0 Setup record it does not own.');
        Assert.IsFalse(ErrorText.Contains(UntrustedServiceUrlErr), 'Pagero must not process an OAuth 2.0 Setup record it does not own.');
    end;

    [HttpClientHandler]
    internal procedure TokenEndpointHandler(Request: TestHttpRequestMessage; var Response: TestHttpResponseMessage): Boolean
    begin
        Response.HttpStatusCode := 400;
        Response.Content.WriteFrom('{"error":"invalid_grant"}');
        exit(false);
    end;

    local procedure InitSetup(var ConnectionSetup: Record "E-Doc. Ext. Connection Setup")
    begin
        if ConnectionSetup.Get() then
            ConnectionSetup.DeleteAll();
        PageroAuth.InitConnectionSetup();
        ConnectionSetup.Get();
    end;

    local procedure InitPageroOAuthSetup(var OAuth20Setup: Record "OAuth 2.0 Setup"; ServiceUrl: Text[250])
    begin
        if OAuth20Setup.Get(PageroOAuthSetupCodeTok) then
            OAuth20Setup.Delete();
        OAuth20Setup.Init();
        OAuth20Setup.Code := PageroOAuthSetupCodeTok;
        OAuth20Setup."Service URL" := ServiceUrl;
        OAuth20Setup."Authorization URL Path" := '/oauth-authorize';
        OAuth20Setup."Access Token URL Path" := '/oauth-token';
        OAuth20Setup."Refresh Token URL Path" := '/oauth-token';
        OAuth20Setup."Authorization Response Type" := 'code';
        OAuth20Setup."Daily Limit" := 1000;
        OAuth20Setup."Token DataScope" := OAuth20Setup."Token DataScope"::Company;
        OAuth20Setup."Access Token Due DateTime" := CurrentDateTime() - 60 * 1000;
        OAuth20Setup.Insert();
    end;

    var
        Assert: Codeunit Assert;
        PageroAuth: Codeunit "Pagero Auth.";
        AuthUrlTok: Label 'https://sso.pageroonline.com/oauth/v2', Locked = true;
        PageroOAuthSetupCodeTok: Label 'EDocPagero', Locked = true;
        OtherOAuthSetupCodeTok: Label 'NOTPAGERO', Locked = true;
        UntrustedServiceUrlErr: Label 'does not point to Pagero Online', Locked = true;
        PageroAuthenticationFailedErr: Label 'Authentication failed, check your credentials in the E-Document service card.', Locked = true;
        StoredUrlMsg: Label 'A same-host URL should be returned unchanged.';
        FallbackUrlMsg: Label 'A URL that does not match the Pagero scheme, host and port should fall back to the hardcoded value.';
}
