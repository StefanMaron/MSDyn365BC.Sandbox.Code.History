// ------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License. See License.txt in the project root for license information.
// ------------------------------------------------------------------------------------------------

namespace System.Test.Email;

using System.Email;

page 134685 "Email Attachments Test"
{
    PageType = Card;
    SourceTable = "Email Message Attachment";
    Permissions = tabledata "Email Message Attachment" = r;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Caption = 'Email Attachments Test';

    layout
    {
        area(Content)
        {
            part(Attachments; "Email Attachments")
            {
                ApplicationArea = All;
                SubPageLink = "Email Message Id" = field("Email Message Id");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(EnableEditing)
            {
                ApplicationArea = All;
                Caption = 'Enable Editing';
                Image = Edit;
                ToolTip = 'Enables attachment editing for the test.';

                trigger OnAction()
                begin
                    UpdateValues(true);
                end;
            }
            action(DisableEditing)
            {
                ApplicationArea = All;
                Caption = 'Disable Editing';
                Image = View;
                ToolTip = 'Disables attachment editing for the test.';

                trigger OnAction()
                begin
                    UpdateValues(false);
                end;
            }
        }
    }

    local procedure UpdateValues(EmailEditable: Boolean)
    var
        EmailMessageImpl: Codeunit "Email Message Impl.";
    begin
        EmailMessageImpl.Get(Rec."Email Message Id");
        CurrPage.Attachments.Page.UpdateValues(EmailMessageImpl, EmailEditable);
    end;
}
