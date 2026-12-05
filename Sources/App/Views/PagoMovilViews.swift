import SwiftUI

struct QuickPagoMovilSheet: View {
    @Bindable var store: ValoStore
    @Environment(\.dismiss) private var dismiss
    @State private var includeAmount: Bool = false
    @State private var amountBsText: String = ""
    @State private var showAddAccountSheet: Bool = false

    var body: some View {
        NavigationStack {
            List {
                if store.pmAccounts.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label("Sin cuentas de Pago Móvil", systemImage: "building.columns")
                        } description: {
                            Text("Registra tu banco, cédula y teléfono una sola vez para compartir o copiar en formato bancario.")
                        } actions: {
                            Button("Agregar mi primera cuenta") {
                                showAddAccountSheet = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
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
                                    }
                                    Spacer()
                                    if store.activePmAccount?.id == acc.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.blue)
                                    }
                                }
                            }
                        }
                    }

                    PagoMovilOutputSection(
                        store: store,
                        includeAmount: $includeAmount,
                        amountBsText: $amountBsText
                    )
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pago Móvil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showAddAccountSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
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
            }
        }
    }
}

struct PagoMovilToolView: View {
    @Bindable var store: ValoStore
    @State private var includeAmount: Bool = false
    @State private var amountBsText: String = ""
    @State private var showFormSheet: Bool = false
    @State private var accountToEdit: PagoMovilAccount? = nil

    var body: some View {
        List {
            Section {
                CompactRatesHeaderRow(store: store)
            }

            Section {
                if store.pmAccounts.isEmpty {
                    Text("Aún no tienes cuentas guardadas. Toca «Agregar cuenta» para registrar cualquiera de los 27 bancos afiliados.")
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
                                    if !acc.alias.isEmpty {
                                        Text(acc.alias)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.blue)
                                    }
                                }
                                Spacer()
                                if store.activePmAccount?.id == acc.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                if let idx = store.pmAccounts.firstIndex(of: acc) {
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

                Button {
                    accountToEdit = nil
                    showFormSheet = true
                } label: {
                    Label("Agregar cuenta de Pago Móvil", systemImage: "plus.circle.fill")
                        .fontWeight(.semibold)
                }
            } header: {
                Text("Mis Cuentas Afiliadas")
            } footer: {
                Text("Desliza una cuenta hacia la izquierda para editarla o eliminarla.")
            }

            if store.activePmAccount != nil {
                PagoMovilOutputSection(
                    store: store,
                    includeAmount: $includeAmount,
                    amountBsText: $amountBsText
                )
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Datos de Pago Móvil")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            let calcBs = store.currentCalculatedBsAmount
            if calcBs > 0 && amountBsText.isEmpty {
                amountBsText = ValoFormat.bankAmount(calcBs)
                includeAmount = true
            }
        }
        .sheet(isPresented: $showFormSheet) {
            PagoMovilAccountFormSheet(store: store, editingAccount: accountToEdit)
        }
    }
}

struct PagoMovilOutputSection: View {
    @Bindable var store: ValoStore
    @Binding var includeAmount: Bool
    @Binding var amountBsText: String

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

                if includeAmount {
                    HStack {
                        Text("Monto (Bs)")
                        Spacer()
                        TextField("0,00", text: $amountBsText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.bold).monospacedDigit())
                        if store.currentCalculatedBsAmount > 0 {
                            Button("Usar Calc.") {
                                amountBsText = ValoFormat.bankAmount(store.currentCalculatedBsAmount)
                            }
                            .font(.caption.weight(.bold))
                            .buttonStyle(.bordered)
                        }
                    }
                }

                // Vista previa multi-línea claramente diferenciada (Banco, Cédula/RIF, Teléfono [+ Monto])
                Text(outputs.readable)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.primary)
                    .padding(.vertical, 4)
                    .textSelection(.enabled)

                Button {
                    UIPasteboard.general.string = outputs.bankPlain
                    store.triggerSuccessHaptic()
                    store.showToast("Copiado para pegar en tu App Bancaria")
                } label: {
                    Label("Copiar para App Bancaria", systemImage: "doc.on.clipboard")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                ShareLink(item: outputs.readable) {
                    Label("Compartir por WhatsApp / Apps", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

struct PagoMovilAccountFormSheet: View {
    @Bindable var store: ValoStore
    let editingAccount: PagoMovilAccount?
    @Environment(\.dismiss) private var dismiss

    @State private var bankCode: String = "0102"
    @State private var docType: String = "V"
    @State private var docNumber: String = ""
    @State private var phonePrefix: String = "0412"
    @State private var phoneNumber: String = ""
    @State private var alias: String = ""

    private let docTypes = ["V", "E", "J", "P", "G"]
    private let prefixes = ["0412", "0422", "0414", "0424", "0416", "0426"]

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
                    Picker("Tipo", selection: $docType) {
                        ForEach(docTypes, id: \.self) { t in
                            Text(t).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("Número de Cédula o RIF (sin puntos)", text: $docNumber)
                        .keyboardType(.numberPad)
                        .font(.body.monospacedDigit())
                }

                Section("Teléfono Afiliado") {
                    Picker("Operadora", selection: $phonePrefix) {
                        ForEach(prefixes, id: \.self) { p in
                            Text(p).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("7 dígitos restantes (ej. 1234567)", text: $phoneNumber)
                        .keyboardType(.numberPad)
                        .font(.body.monospacedDigit())
                }

                Section("Etiqueta Opcional") {
                    TextField("Alias (ej. Personal, Negocio)", text: $alias)
                }
            }
            .navigationTitle(editingAccount == nil ? "Nueva Cuenta" : "Editar Cuenta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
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
                    alias = acc.alias
                }
            }
        }
    }

    private func save() {
        let cleanDoc = String(docNumber.filter(\.isNumber).prefix(10))
        let cleanPhone = String(phoneNumber.filter(\.isNumber).prefix(7))
        let acc = PagoMovilAccount(
            id: editingAccount?.id ?? UUID().uuidString,
            bankCode: bankCode,
            bankName: VenezuelaBanks.name(for: bankCode),
            docType: docType,
            docNumber: cleanDoc,
            phonePrefix: phonePrefix,
            phoneNumber: cleanPhone,
            alias: alias.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store.savePmAccount(acc)
        dismiss()
    }
}
