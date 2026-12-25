// ------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License. See License.txt in the project root for license information.
// ------------------------------------------------------------------------------------------------

namespace System.Email;

using System.Integration;
using System.Telemetry;

page 8889 "Email Attachments"
{
    PageType = ListPart;
    SourceTable = "Email Message Attachment";
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    ShowFilter = false;
    Permissions = tabledata "Email Message Attachment" = rmd,
                  tabledata "Sent Email" = r,
                  tabledata "Email Outbox" = r;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(FileName; Rec."Attachment Name")
                {
                    ApplicationArea = All;
                    Caption = 'File Name';
                    ToolTip = 'Specifies the name of the attachment';

                    trigger OnDrillDown()
                    var
                        EmailEditor: Codeunit "Email Editor";
                    begin
                        CheckAttachmentPermissions(Rec, false);
                        EmailEditor.DownloadAttachment(Rec.Data.MediaId(), Rec."Attachment Name");
                        CurrPage.Update(false);
                    end;
                }
                field(FileSize; AttachmentFileSize)
                {
                    ApplicationArea = All;
                    Width = 10;
                    Caption = 'File Size';
                    ToolTip = 'Specifies the size of the attachment';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            fileuploadaction(UploadMultiple)
            {
                ApplicationArea = All;
                Image = Attach;
                Caption = 'Add files';
                ToolTip = 'Attach files, such as documents or images, to the email.';
                Scope = Page;
                Visible = IsEmailEditable;

                trigger OnAction(files: List of [FileUpload])
                var
                    EmailEditor: Codeunit "Email Editor";
                    SingleFile: FileUpload;
                begin
                    CheckMessagePermissions(EmailMessageId, true);
                    foreach SingleFile in files do
                        EmailEditor.UploadAttachment(EmailMessageImpl, SingleFile);

                    UpdateDeleteActionEnablement();
                end;
            }
            action(UploadFromScenario)
            {
                ApplicationArea = All;
                Image = Attach;
                Caption = 'Add files from default selection';
                ToolTip = 'Add additional attachments from default email attachments. These files are not attached by default.';
                Scope = Page;
                Visible = IsEmailEditable;

                trigger OnAction()
                var
                    TempEmailAttachments: Record "Email Attachments";
                    FeatureTelemetry: Codeunit "Feature Telemetry";
                    EmailChooseScenarioAttachments: Page "Email Choose Scenario Attach";
                begin
                    CheckMessagePermissions(EmailMessageId, true);
                    EmailChooseScenarioAttachments.SetEmailScenario(EmailScenario);

                    EmailChooseScenarioAttachments.LookupMode(true);
                    if EmailChooseScenarioAttachments.RunModal() = Action::LookupOK then begin
                        FeatureTelemetry.LogUptake('0000I8R', 'Email Default Attachments', Enum::"Feature Uptake Status"::Used);

                        EmailChooseScenarioAttachments.GetSelectedAttachments(TempEmailAttachments);
                        EmailMessageImpl.Get(EmailMessageId);
                        EmailMessageImpl.AddAttachmentsFromScenario(TempEmailAttachments);

                        FeatureTelemetry.LogUsage('0000I8T', 'Email Default Attachments', 'Upload attachments from scenarios');
                    end;
                    UpdateDeleteActionEnablement();
                end;

            }

            action(SourceAttachments)
            {
                ApplicationArea = All;
                Image = Attach;
                Caption = 'Add file from source document';
                ToolTip = 'Attach a file that was originally attached to the source document, such as a Customer Record, Sales Invoice, etc.';
                Scope = Page;
                Visible = IsEmailEditable;

                trigger OnAction()
                var
                    EmailEditor: Codeunit "Email Editor";
                begin
                    CheckMessagePermissions(EmailMessageId, true);
                    EmailEditor.AttachFromRelatedRecords(EmailMessageId);
                    EmailMessageImpl.Get(EmailMessageId); // refresh the record on the email message implementation
                    UpdateDeleteActionEnablement();
                end;
            }

            action(WordTemplate)
            {
                ApplicationArea = All;
                Image = Word;
                Caption = 'Add file from Word template';
                ToolTip = 'Create and attach a document using a Word Template.';
                Scope = Page;
                Visible = IsEmailEditable;

                trigger OnAction()
                var
                    EmailEditor: Codeunit "Email Editor";
                begin
                    CheckMessagePermissions(EmailMessageId, true);
                    EmailEditor.AttachFromWordTemplate(EmailMessageImpl, EmailMessageId);
                    UpdateDeleteActionEnablement();
                end;
            }

            action(EditInOneDrive)
            {
                ApplicationArea = All;
                Image = Cloud;
                Caption = 'Edit in OneDrive';
                ToolTip = 'Copy the file to your Business Central folder in OneDrive and open it in a new window so you can edit the file.', Comment = 'OneDrive should not be translated';
                Scope = Repeater;
                Visible = EditOptionVisible;

                trigger OnAction()
                var
                    TempDocumentSharing: Record "Document Sharing" temporary;
                    DocumentSharingCodeunit: Codeunit "Document Sharing";
                    TextSplit: List of [Text];
                    Value: Text;
                    PreviousLength: Integer;
                    InStream: InStream;
                    OutStream: OutStream;
                begin
                    CheckAttachmentPermissions(Rec, true);
                    TempDocumentSharing.Name := Rec."Attachment Name";
                    TextSplit := Rec."Attachment Name".Split('.');
                    TextSplit.Get(TextSplit.Count(), Value);
                    TempDocumentSharing.Extension := CopyStr('.' + Value, 1, MaxStrLen(TempDocumentSharing.Extension));

                    TempDocumentSharing."Document Sharing Intent" := Enum::"Document Sharing Intent"::Edit;

                    TempDocumentSharing.Data.CreateOutStream(OutStream);
                    Rec.Data.ExportStream(OutStream);
                    PreviousLength := TempDocumentSharing.Data.Length;

                    TempDocumentSharing.Insert();
                    DocumentSharingCodeunit.Share(TempDocumentSharing);

                    if TempDocumentSharing.Data.Length <> PreviousLength then begin
                        TempDocumentSharing.Data.CreateInStream(InStream);
                        Rec.Data.ImportStream(InStream, '', Rec."Content Type");
                        Rec.Modify();
                    end;
                end;
            }

            action(Delete)
            {
                ApplicationArea = All;
                Enabled = DeleteActionEnabled;
                Image = Delete;
                Caption = 'Delete';
                ToolTip = 'Delete the selected row.';
                Scope = Repeater;
                Visible = IsEmailEditable;

                trigger OnAction()
                var
                    EmailMessageAttachment: Record "Email Message Attachment";
                begin
                    CheckAttachmentPermissions(Rec, true);
                    if Confirm(DeleteQst) then begin
                        CurrPage.SetSelectionFilter(EmailMessageAttachment);
                        DeleteAttachments(EmailMessageAttachment);
                        UpdateDeleteActionEnablement();
                    end;
                end;
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        CheckAttachmentPermissions(Rec, false);
        AttachmentFileSize := EmailMessageImpl.FormatFileSize(Rec.Length);
    end;

    trigger OnAfterGetCurrRecord()
    var
        DocumentSharing: Codeunit "Document Sharing";
    begin
        if Rec.Id <> 0 then
            CheckAttachmentPermissions(Rec, false);
        EditOptionVisible := false;
        if IsEmailEditable then
            EditOptionVisible := DocumentSharing.ShareEnabled(Enum::"Document Sharing Source"::System) and DocumentSharing.EditEnabledForFile(Rec."Attachment Name");
    end;

    internal procedure DeleteAttachments(var SelectedAttachments: Record "Email Message Attachment")
    var
        Attachment: Record "Email Message Attachment";
        SelectedAttachmentToValidate: Record "Email Message Attachment";
        AttachmentIds: List of [BigInteger];
        AttachmentId: BigInteger;
    begin
        if SelectedAttachments.FindSet(true) then
            repeat
                SelectedAttachmentToValidate := SelectedAttachments;
                CheckAttachmentPermissions(SelectedAttachmentToValidate, true);
                AttachmentIds.Add(SelectedAttachmentToValidate.Id);
            until SelectedAttachments.Next() = 0;

        foreach AttachmentId in AttachmentIds do begin
            Attachment.Get(AttachmentId);
            Attachment.Delete();
        end;
    end;

    local procedure CheckAttachmentPermissions(var Attachment: Record "Email Message Attachment"; RequireEditable: Boolean)
    var
        StoredAttachment: Record "Email Message Attachment";
    begin
        if not StoredAttachment.Get(Attachment.Id) then
            Error(EmailMessageOpenPermissionErr);
        if StoredAttachment."Email Message Id" <> Attachment."Email Message Id" then
            Error(EmailMessageOpenPermissionErr);
        CheckMessagePermissions(StoredAttachment."Email Message Id", RequireEditable);
        Attachment := StoredAttachment;
    end;

    local procedure CheckMessagePermissions(MessageId: Guid; RequireEditable: Boolean)
    var
        SentEmail: Record "Sent Email";
        EmailOutbox: Record "Email Outbox";
        EmailViewer: Codeunit "Email Viewer";
        EmailEditor: Codeunit "Email Editor";
    begin
        if IsNullGuid(MessageId) then
            Error(EmailMessageOpenPermissionErr);

        SentEmail.SetRange("Message Id", MessageId);
        if SentEmail.FindFirst() then begin
            EmailViewer.CheckPermissions(SentEmail);
            if RequireEditable then
                Error(EmailMessageOpenPermissionErr);
            exit;
        end;

        EmailOutbox.SetRange("Message Id", MessageId);
        if not EmailOutbox.FindFirst() then
            Error(EmailMessageOpenPermissionErr);
        EmailEditor.CheckPermissions(EmailOutbox);
        if RequireEditable then begin
            if IsNullGuid(EmailMessageId) or (MessageId <> EmailMessageId) then
                Error(EmailMessageOpenPermissionErr);
            if EmailOutbox.Status in [Enum::"Email Status"::Queued, Enum::"Email Status"::Processing] then
                Error(EmailMessageOpenPermissionErr);
        end;
    end;

    protected procedure GetEmailMessage() EmailMessage: Codeunit "Email Message"
    begin
        EmailMessage.Get(EmailMessageId);
    end;

    protected procedure UpdateDeleteActionEnablement()
    var
        EmailMessageAttachment: Record "Email Message Attachment";
    begin
        EmailMessageAttachment.SetFilter("Email Message Id", EmailMessageId);
        DeleteActionEnabled := not EmailMessageAttachment.IsEmpty();
        CurrPage.Update();
    end;

    internal procedure UpdateValues(SourceEmailMessageImpl: Codeunit "Email Message Impl."; EmailEditable: Boolean)
    begin
        EmailMessageId := SourceEmailMessageImpl.GetId();
        EmailMessageImpl := SourceEmailMessageImpl;

        IsEmailEditable := EmailEditable;
        UpdateDeleteActionEnablement();
    end;

    internal procedure UpdateEmailScenario(Scenario: Enum "Email Scenario")
    begin
        EmailScenario := Scenario;
    end;

    protected var
        DeleteActionEnabled: Boolean;
        EditOptionVisible: Boolean;
        IsEmailEditable: Boolean;
        AttachmentFileSize: Text;
        EmailMessageId: Guid;
        EmailScenario: Enum "Email Scenario";

    var
        EmailMessageImpl: Codeunit "Email Message Impl.";
        DeleteQst: Label 'Go ahead and delete?';
        EmailMessageOpenPermissionErr: Label 'You do not have permission to open the email message.';
}