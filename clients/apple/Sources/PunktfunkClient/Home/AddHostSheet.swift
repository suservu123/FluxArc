// Add a host: name (optional) + address + port + Wake-on-LAN MAC → a card in the grid. A blank
// MAC is learned from the host's advert; the host page edits a saved host in place. The first
// connection runs the trust flow (`ConnectFlow`).

import PunktfunkKit
import SwiftUI

struct AddHostSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSave: (StoredHost) -> Void
    #if os(macOS)
    var onMoonlight: (String) -> Void = { _ in }
    @State private var moonlight = false
    @State private var advanced = false
    @FocusState private var addressFocused: Bool
    #endif

    @State private var name = ""
    @State private var address = ""
    /// Text, as every host form keeps it: a number field writes its value only on commit, and
    /// a tap on Add Host straight after typing would save the port from before.
    @State private var port = String(HostFormDraft.defaultPort)
    @State private var mac = ""
    #if !os(tvOS)
    /// Share the clipboard with this host (design clipboard-and-file-transfer.md §5.3). Off by
    /// default; honored only when the host advertises the capability at connect. Absent on tvOS,
    /// which has no pasteboard to share.
    @State private var clipboardSync = false
    #endif
    #if os(tvOS)
    private enum EditField: String, Identifiable {
        case name, address, port, mac
        var id: String { rawValue }
    }
    @State private var editingField: EditField?
    #endif
    #if os(visionOS)
    /// The form's rows, measured: a visionOS sheet ignores detents and a Form has no height of its
    /// own, so the form is pinned to this and the sheet fits the result.
    @State private var formHeight: CGFloat?
    /// One gap round the close button, the form and the action, past the sheet's round corners.
    private static let margin: CGFloat = 24
    #else
    private static let margin: CGFloat = 16
    #endif

    @ViewBuilder private var extraRows: some View {
        TextField(
            String(localized: L10n.hostsFieldMac), text: $mac,
            prompt: Text(L10n.hostsFieldMacPlaceholder))
            .accessibilityLabel(L10n.hostsFieldMac)
            .autocorrectionDisabled()
            #if os(iOS) || os(visionOS)
            .textInputAutocapitalization(.never)
            #endif
        #if !os(tvOS)
        Toggle(L10n.hostsClipboard, isOn: $clipboardSync)
        #endif
    }

    #if !os(tvOS)
    private var addressField: some View {
        TextField(
            String(localized: L10n.hostsFieldAddress), text: $address,
            prompt: Text(L10n.hostsFieldAddressPlaceholder))
            .accessibilityLabel(L10n.hostsFieldAddress)
            .autocorrectionDisabled()
            #if os(iOS) || os(visionOS)
            .textInputAutocapitalization(.never)
            .keyboardType(.URL)
            #endif
    }
    #endif

    #if os(macOS)
    @ViewBuilder private var macAdvanced: some View {
        TextField(
            String(localized: L10n.hostsFieldPort), text: $port,
            prompt: Text(verbatim: String(HostFormDraft.defaultPort)))
            .accessibilityLabel(L10n.hostsFieldPort)
        VStack(alignment: .leading, spacing: 6) {
            TextField(String(localized: L10n.hostsFieldMac), text: $mac, prompt: Text(verbatim: "aa:bb:cc:dd:ee:ff"))
                .accessibilityLabel(L10n.hostsFieldMac)
                .autocorrectionDisabled()
            Text("Optional. FluxArc uses it to wake the PC, and learns it by itself when it finds the PC on your network.")
                .settingNote()
        }
    }

    private var missing: String? {
        switch draft.problem {
        case .emptyAddress: "Enter the PC's address first."
        case .badPort: "The port must be between 1 and 65535."
        case nil: nil
        }
    }
    #endif

    /// One rule for every host form (see `HostFormDraft`): a blank port means the default, an
    /// out-of-range one is refused rather than silently clamped, and a pasted `address:port` is
    /// split rather than stored whole.
    private var draft: HostFormDraft {
        HostFormDraft(name: name, address: address, port: port)
    }
    private var canSave: Bool { draft.canSave }

    var body: some View {
        #if os(tvOS)
        // No inline text editing on tvOS — Settings-style value rows; pressing one
        // raises the SYSTEM fullscreen keyboard (TVTextEntry).
        VStack(spacing: 24) {
            TVFieldRow(
                label: String(localized: L10n.hostsFieldName), value: name,
                placeholder: String(localized: L10n.hostsFieldNamePlaceholder)
            ) { editingField = .name }
            TVFieldRow(
                label: String(localized: L10n.hostsFieldAddress), value: address,
                placeholder: String(localized: L10n.hostsFieldAddressPlaceholder)
            ) { editingField = .address }
            TVFieldRow(
                label: String(localized: L10n.hostsFieldPort), value: port, placeholder: ""
            ) { editingField = .port }
            TVFieldRow(
                label: String(localized: L10n.hostsFieldMac), value: mac,
                placeholder: String(localized: L10n.hostsFieldMacPlaceholder)
            ) { editingField = .mac }
            HStack(spacing: 32) {
                Button(L10n.commonCancel, role: .cancel) { dismiss() }
                Button(L10n.hostsAddConfirm) { save() }.disabled(!canSave)
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: 1000)
        .padding(60)
        .navigationTitle(L10n.hostsAddTitle)
        .fullScreenCover(item: $editingField) { field in
            switch field {
            case .name:
                TVTextEntry(title: String(localized: L10n.hostsFieldNamePlaceholder), text: name) {
                    name = $0
                    editingField = nil
                }
            case .address:
                TVTextEntry(
                    title: String(localized: L10n.hostsFieldAddressPlaceholder), text: address,
                    keyboardType: .URL
                ) {
                    address = $0.trimmingCharacters(in: .whitespaces)
                    editingField = nil
                }
            case .port:
                TVTextEntry(
                    title: String(localized: L10n.hostsFieldPort), text: port,
                    keyboardType: .numberPad
                ) {
                    if let value = Int($0.withASCIIDigits), (1...65535).contains(value) {
                        port = String(value)
                    }
                    editingField = nil
                }
            case .mac:
                TVTextEntry(title: String(localized: L10n.appleHostsFieldMacEntry), text: mac) {
                    mac = $0.trimmingCharacters(in: .whitespaces)
                    editingField = nil
                }
            }
        }
        #else
        VStack(spacing: 0) {
            #if os(visionOS)
            // A visionOS sheet doesn't swipe away: the close button is the way out without adding
            // a host. Untinted, so the brand tint stays on the one primary action.
            HStack {
                Text(L10n.hostsAddTitle)
                    .font(.geist(22, .semibold, relativeTo: .title3))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(L10n.commonClose, systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                    .tint(nil)
            }
            .padding([.top, .horizontal], Self.margin)
            #endif
            // A field's title is not its accessibility label in an iOS form, which shows the
            // prompt alone: unlabelled, the port field reads as a bare number.
            Form {
                #if os(macOS)
                TailnetSection(name: $name, address: $address)
                addressField.focused($addressFocused)
                VStack(alignment: .leading, spacing: 5) {
                    Picker(selection: $moonlight) {
                        Text(verbatim: "Punktfunk (FluxArc)").tag(false)
                        Text(verbatim: "Moonlight (Sunshine, Apollo)").tag(true)
                    } label: { Text(verbatim: "Host type") }
                    Text("Pick the program that runs on the PC: Punktfunk, or Sunshine or Apollo.").settingNote()
                }
                #endif
                if showsHostRows {
                    TextField(
                        String(localized: L10n.hostsFieldName), text: $name,
                        prompt: Text(L10n.hostsFieldNamePlaceholder))
                        .accessibilityLabel(L10n.hostsFieldName)
                }
                #if !os(macOS)
                addressField
                TextField(
                    String(localized: L10n.hostsFieldPort), text: $port,
                    prompt: Text(verbatim: String(HostFormDraft.defaultPort)))
                    .accessibilityLabel(L10n.hostsFieldPort)
                    #if os(iOS) || os(visionOS)
                    .keyboardType(.numberPad)
                    #endif
                #endif
                #if os(macOS)
                if showsHostRows {
                    Toggle(L10n.hostsClipboard, isOn: $clipboardSync)
                    DisclosureGroup(isExpanded: $advanced) { macAdvanced } label: { Text("Advanced").foldLabel($advanced) }
                }
                #else
                extraRows
                #endif
            }
            #if !os(tvOS)
            .formStyle(.grouped).dsFormBackdrop()
            #endif
            #if os(iOS) || os(visionOS)
            // The first detent fits the form, so it only scrolls when a larger text size or the
            // keyboard crowds it.
            .scrollBounceBehavior(.basedOnSize)
            #endif
            #if os(visionOS)
            // The form's own margins differ from the sheet's; `margin` below sets every gap.
            .contentMargins(0, for: .scrollContent)
            .onScrollGeometryChange(for: CGFloat.self) {
                $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom
            } action: { _, height in
                // The first reading lands before any row is laid out.
                if height > 0 { formHeight = height }
            }
            // A first guess, not nil: an unsized form fits to zero and never lays out a row.
            .frame(height: formHeight ?? 400)
            .padding([.top, .horizontal], Self.margin)
            #endif
            #if os(macOS)
            // macOS ONLY: the grouped form's default system text is oversized next to the app's
            // Geist typography, so the panel reads out of place at full size. iOS keeps the app's
            // body size: a touch target and a field label there are not a Mac panel's.
            .font(.geist(12, relativeTo: .callout))
            .controlSize(.small)
            #endif
            #if os(macOS)
            HStack {
                Button(L10n.commonCancel, role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if let missing {
                    Text(missing).font(.geist(12, relativeTo: .footnote)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                Button(L10n.hostsAddConfirm) { save() }
                    .glassProminentButtonStyle()
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding(16)
            #else
            Button { save() } label: {
                Text(L10n.hostsAddConfirm).frame(maxWidth: .infinity)
            }
                .glassProminentButtonStyle()
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
                .padding(Self.margin)
            #endif
        }
        #if os(iOS)
        // The first detent fits four fields, the clipboard toggle and the action row; large is
        // for the keyboard and bigger text.
        .presentationDetents([.height(436), .large])
        .presentationDragIndicator(.visible)
        #elseif os(visionOS)
        .presentationSizing(.form.fitted(horizontal: false, vertical: true))
        #endif
        #if os(macOS)
        .frame(width: 440)
        .onAppear { addressFocused = true }
        .fixedSize(horizontal: false, vertical: true)
        #endif
        #endif
    }

    private var showsHostRows: Bool {
        #if os(macOS)
        !moonlight
        #else
        true
        #endif
    }

    private func save() {
        #if os(macOS)
        if moonlight {
            let new = address.trimmingCharacters(in: .whitespaces)
            MoonlightHosts.add(new)
            onMoonlight(new)
            return dismiss()
        }
        #endif
        var host = StoredHost(name: "", address: "")
        draft.apply(to: &host)
        host.macAddresses = HostFormDraft.parseMacs(mac)
        #if !os(tvOS)
        // nil when off: the key stays absent from the saved JSON (forward-compat, and "never
        // opted in" and "opted out" read the same — off).
        host.clipboardSync = clipboardSync ? true : nil
        #endif
        onSave(host)
        dismiss()
    }
}
