import SwiftUI

struct QuickPagoMovilSheet: View {
    @Bindable var store: ValoStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isAmountFocused: Bool
    @State private var includeAmount: Bool = false
    @State private var amountBsText: String = ""
    @State private var showAddAccountSheet: Bool = false

    var body: some View {
        NavigationStack {
            List {
                if store.pmAccounts.isEmpty {
                    Section {
                        VStack(spacing: 14) {
                            Image(systemName: "building.columns.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(.blue)
                            Text("Sin cuentas de Pago Móvil")
                                .font(.headline)
                            Text("Registra tu banco, cédula y teléfono una sola vez para compartir o copiar tus datos en segundos.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            ValoPrimaryButton(title: "Agregar mi primera cuenta", systemImage: "plus.circle.fill") {
                                showAddAccountSheet = true
                            }
                        }
                        .padding(.vertical, 12)
                    }
                } else {
                    Section("Banco a utilizar") {
                        ForEach(store.pmAccounts) { acc in
                            Button {
                                store.selectPmAccount(acc.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(acc.bankCode)
                                                .font(.caption.weight(.bold).monospaced())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                                                .foregroundStyle(.blue)
                                            Text(acc.bankName)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                        }
                                        Text("\(acc.readableDoc) • \(acc.readablePhone)\(acc.alias.isEmpty ? "" : " (\(acc.alias))")")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                        if !acc.cleanBeneficiary.isEmpty {
                                            Text("👤 \(acc.cleanBeneficiary)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if store.activePmAccount?.id == acc.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.blue)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    PagoMovilOutputSection(
                        store: store,
                        includeAmount: $includeAmount,
                        amountBsText: $amountBsText,
                        isAmountFocused: $isAmountFocused
                    )
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pago Móvil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isAmountFocused = false
                        showAddAccountSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if isAmountFocused {
                        Button("Listo") { isAmountFocused = false }
                            .fontWeight(.bold)
                    }
                    Button("Cerrar") {
                        isAmountFocused = false
                        dismiss()
                    }
                }
            }
            .onAppear {
                let calcBs = store.currentCalculatedBsAmount
                if calcBs > 0 {
                    amountBsText = ValoFormat.bankAmount(calcBs)
                    includeAmount = true
                } else {
                    includeAmount = false
                }
            }
            .sheet(isPresented: $showAddAccountSheet) {
                PagoMovilAccountFormSheet(store: store, editingAccount: nil)
                    .preferredColorScheme(store.preferredColorScheme)
            }
        }
    }
}

struct PagoMovilToolView: View {
    @Bindable var store: ValoStore
    @FocusState private var isAmountFocused: Bool
    @State private var includeAmount: Bool = false
    @State private var amountBsText: String = ""
    @State private var showFormSheet: Bool = false
    @State private var accountToEdit: PagoMovilAccount? = nil

    var body: some View {
        List {
            Section {
                if store.pmAccounts.isEmpty {
                    Text("Aún no tienes cuentas guardadas. Toca el botón inferior para registrar cualquiera de los 27 bancos afiliados.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.pmAccounts) { acc in
                        Button {
                            store.selectPmAccount(acc.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(acc.bankCode)
                                            .font(.caption.weight(.bold).monospaced())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                                            .foregroundStyle(.blue)
                                        Text(acc.bankName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                    Text("\(acc.readableDoc) • \(acc.readablePhone)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    if !acc.cleanBeneficiary.isEmpty || !acc.alias.isEmpty {
                                        HStack(spacing: 6) {
                                            if !acc.cleanBeneficiary.isEmpty {
                                                Text("👤 \(acc.cleanBeneficiary)")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.secondary)
                                            }
                                            if !acc.alias.isEmpty {
                                                Text(acc.alias)
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.blue)
                                            }
                                        }
                                    }
                                }
                                Spacer()
                                if store.activePmAccount?.id == acc.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                if let idx = store.pmAccounts.firstIndex(where: { $0.id == acc.id }) {
                                    store.deletePmAccounts(at: IndexSet(integer: idx))
                                }
                            } label: {
                                Label("Eliminar", systemImage: "trash")
                            }

                            Button {
                                accountToEdit = acc
                                showFormSheet = true
                            } label: {
                                Label("Editar", systemImage: "pencil")
                            }
                            .tint(.orange)
                        }
                    }
                }

                ValoSecondaryButton(title: "Agregar cuenta de Pago Móvil", systemImage: "plus.circle.fill") {
                    accountToEdit = nil
                    showFormSheet = true
                }
                .padding(.vertical, 4)
            } header: {
                Text("Mis Cuentas Afiliadas")
            } footer: {
                Text("Desliza una cuenta hacia la izquierda para editarla o eliminarla.")
            }

            if store.activePmAccount != nil {
                PagoMovilOutputSection(
                    store: store,
                    includeAmount: $includeAmount,
                    amountBsText: $amountBsText,
                    isAmountFocused: $isAmountFocused
                )
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Datos de Pago Móvil")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isAmountFocused {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { isAmountFocused = false }
                        .fontWeight(.bold)
                }
            }
        }
        .onAppear {
            let calcBs = store.currentCalculatedBsAmount
            if calcBs > 0 && amountBsText.isEmpty {
                amountBsText = ValoFormat.bankAmount(calcBs)
                includeAmount = true
            }
        }
        .sheet(isPresented: $showFormSheet) {
            PagoMovilAccountFormSheet(store: store, editingAccount: accountToEdit)
                .preferredColorScheme(store.preferredColorScheme)
        }
    }
}

struct PagoMovilOutputSection: View {
    @Bindable var store: ValoStore
    @Binding var includeAmount: Bool
    @Binding var amountBsText: String
    var isAmountFocused: FocusState<Bool>.Binding

    var body: some View {
        if let active = store.activePmAccount {
            let numericBs = MathEvaluator.evaluate(amountBsText)
            let outputs = active.formattedOutputs(includeAmount: includeAmount, amountBs: numericBs)

            Section("Modo de Envío y Vista Previa") {
                Picker("Formato", selection: $includeAmount) {
                    Text("📄 Solo mis datos").tag(false)
                    Text("💰 Datos + Monto").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: includeAmount) { _, newValue in
                    if !newValue { isAmountFocused.wrappedValue = false }
                }

                if includeAmount {
                    HStack {
                        Text("Monto (Bs)")
                        Spacer()
                        TextField("0,00", text: $amountBsText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.bold).monospacedDigit())
                            .focused(isAmountFocused)
                        if store.currentCalculatedBsAmount > 0 {
                            Button("Usar Calc.") {
                                isAmountFocused.wrappedValue = false
                                amountBsText = ValoFormat.bankAmount(store.currentCalculatedBsAmount)
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(outputs.readable)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .textSelection(.enabled)

                VStack(spacing: 10) {
                    ValoSecondaryButton(title: "Copiar para App Bancaria", systemImage: "doc.on.clipboard") {
                        isAmountFocused.wrappedValue = false
                        UIPasteboard.general.string = outputs.bankPlain
                        store.triggerSuccessHaptic()
                        store.showToast("Copiado para pegar en tu App Bancaria")
                    }

                    ShareLink(item: outputs.readable) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                            Text("Compartir por WhatsApp / Apps")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Color.blue, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

struct PagoMovilAccountFormSheet: View {
    @Bindable var store: ValoStore
    let editingAccount: PagoMovilAccount?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFieldFocused: Bool

    @State private var bankCode: String = "0102"
    @State private var docType: String = "V"
    @State private var docNumber: String = ""
    @State private var phonePrefix: String = "0412"
    @State private var phoneNumber: String = ""
    @State private var beneficiary: String = ""
    @State private var alias: String = ""

    private let docOptions: [(code: String, label: String)] = [
        ("V", "V — Venezolano"),
        ("E", "E — Extranjero"),
        ("J", "J — Jurídico (RIF)"),
        ("P", "P — Pasaporte"),
        ("G", "G — Gubernamental")
    ]

    private let prefixOptions: [(code: String, label: String)] = [
        ("0412", "0412 — Digitel"),
        ("0422", "0422 — Digitel"),
        ("0414", "0414 — Movistar"),
        ("0424", "0424 — Movistar"),
        ("0416", "0416 — Movilnet"),
        ("0426", "0426 — Movilnet")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Institución Bancaria (27 Bancos SUDEBAN)") {
                    Picker("Banco", selection: $bankCode) {
                        ForEach(VenezuelaBanks.all) { bank in
                            Text(bank.displayLabel).tag(bank.code)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section("Documento de Identidad") {
                    HStack(spacing: 12) {
                        Menu {
                            Picker("Tipo de documento", selection: $docType) {
                                ForEach(docOptions, id: \.code) { item in
                                    Text(item.label).tag(item.code)
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(docType)
                                    .font(.body.weight(.bold).monospaced())
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(.blue)
                            .frame(minWidth: 52)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.borderless)

                        Divider()
                            .frame(height: 24)

                        TextField("Número de Cédula o RIF", text: $docNumber)
                            .keyboardType(.numberPad)
                            .font(.body.monospacedDigit())
                            .focused($isFieldFocused)
                            .onChange(of: docNumber) { _, newVal in
                                let filtered = String(newVal.filter(\.isNumber).prefix(10))
                                if filtered != newVal { docNumber = filtered }
                            }
                    }
                }

                Section("Teléfono Afiliado") {
                    HStack(spacing: 12) {
                        Menu {
                            Picker("Operadora", selection: $phonePrefix) {
                                ForEach(prefixOptions, id: \.code) { item in
                                    Text(item.label).tag(item.code)
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(phonePrefix)
                                    .font(.body.weight(.bold).monospacedDigit())
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(.blue)
                            .frame(minWidth: 74)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.borderless)

                        Divider()
                            .frame(height: 24)

                        TextField("7 dígitos (ej. 1234567)", text: $phoneNumber)
                            .keyboardType(.numberPad)
                            .font(.body.monospacedDigit())
                            .focused($isFieldFocused)
                            .onChange(of: phoneNumber) { _, newVal in
                                let filtered = String(newVal.filter(\.isNumber).prefix(7))
                                if filtered != newVal { phoneNumber = filtered }
                            }
                    }
                }

                Section {
                    TextField("Beneficiario / Titular (ej. Carlos Pérez)", text: $beneficiary)
                        .focused($isFieldFocused)
                        .onChange(of: beneficiary) { _, newVal in
                            let filtered = String(newVal.filter { !$0.isNumber }.prefix(42))
                            if filtered != newVal { beneficiary = filtered }
                        }
                    TextField("Alias interno (ej. Personal, Negocio)", text: $alias)
                        .focused($isFieldFocused)
                } header: {
                    Text("Beneficiario y Etiqueta (Opcionales)")
                } footer: {
                    Text("El nombre del beneficiario permite identificar quién recibe el Pago Móvil al compartir o pegar los datos.")
                }
            }
            .navigationTitle(editingAccount == nil ? "Nueva Cuenta" : "Editar Cuenta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        isFieldFocused = false
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if isFieldFocused {
                        Button("Listo") { isFieldFocused = false }
                    }
                    Button("Guardar") {
                        isFieldFocused = false
                        save()
                    }
                    .fontWeight(.bold)
                    .disabled(docNumber.filter(\.isNumber).count < 5 || phoneNumber.filter(\.isNumber).count != 7)
                }
            }
            .onAppear {
                if let acc = editingAccount {
                    bankCode = acc.bankCode
                    docType = acc.docType
                    docNumber = acc.docNumber
                    phonePrefix = acc.phonePrefix
                    phoneNumber = acc.phoneNumber
                    beneficiary = acc.cleanBeneficiary
                    alias = acc.alias
                }
            }
        }
    }

    private func save() {
        let cleanDoc = String(docNumber.filter(\.isNumber).prefix(10))
        let cleanPhone = String(phoneNumber.filter(\.isNumber).prefix(7))
        let cleanBenef = beneficiary
            .filter { !$0.isNumber }
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let acc = PagoMovilAccount(
            id: editingAccount?.id ?? UUID().uuidString,
            bankCode: bankCode,
            bankName: VenezuelaBanks.name(for: bankCode),
            docType: docType,
            docNumber: cleanDoc,
            phonePrefix: phonePrefix,
            phoneNumber: cleanPhone,
            alias: alias.trimmingCharacters(in: .whitespacesAndNewlines),
            beneficiary: cleanBenef.isEmpty ? nil : String(cleanBenef.prefix(42))
        )
        store.savePmAccount(acc)
        dismiss()
    }
}
