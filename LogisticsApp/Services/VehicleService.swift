import Foundation
import FirebaseFirestore
import FirebaseAuth
import Combine

class VehicleService: ObservableObject {
    private let db = Firestore.firestore()
    @Published var isLoading = false
    
    // MARK: - Save Vehicle Info
    
    func saveVehicleInfo(userId: String, vehicleInfo: VehicleInfo) async throws {
        let vehicleData: [String: Any] = [
            "model": vehicleInfo.model,
            "plateNumber": vehicleInfo.plateNumber,
            "capacity": vehicleInfo.capacity,
            "documents": vehicleInfo.documents != nil ? documentsToDict(vehicleInfo.documents!) : [:]
        ]
        
        try await db.collection("users").document(userId).updateData([
            "vehicleInfo": vehicleData
        ])
    }
    
    // MARK: - Save Document
    
    func saveDocument(userId: String, documentType: DocumentType, documentInfo: DocumentInfo) async throws {
        var documentData: [String: Any] = [
            "number": documentInfo.number,
            "expiryDate": Timestamp(date: documentInfo.expiryDate),
            "isVerified": documentInfo.isVerified
        ]
        
        if let fileURL = documentInfo.fileURL {
            documentData["fileURL"] = fileURL
        }
        
        if let uploadDate = documentInfo.uploadDate {
            documentData["uploadDate"] = Timestamp(date: uploadDate)
        }
        
        let fieldPath = "vehicleInfo.documents.\(documentType.fieldName)"
        
        try await db.collection("users").document(userId).updateData([
            fieldPath: documentData
        ])
    }
    
    // MARK: - Save Vehicle Basic Info
    
    func saveVehicleBasicInfo(userId: String, model: String, plateNumber: String, capacity: String) async throws {
        let vehicleData: [String: Any] = [
            "model": model,
            "plateNumber": plateNumber,
            "capacity": capacity
        ]
        
        try await db.collection("users").document(userId).updateData([
            "vehicleInfo": vehicleData
        ])
    }
    
    // MARK: - Load Vehicle Info
    
    func loadVehicleInfo(userId: String) async throws -> VehicleInfo? {
        let document = try await db.collection("users").document(userId).getDocument()
        
        guard let data = document.data(),
              let vehicleInfoDict = data["vehicleInfo"] as? [String: Any] else {
            return nil
        }
        
        return VehicleInfo.fromDictionary(vehicleInfoDict)
    }
    
    // MARK: - Check Document Expiry
    
    func checkExpiringDocuments(userId: String) async throws -> [String] {
        guard let vehicleInfo = try await loadVehicleInfo(userId: userId),
              let documents = vehicleInfo.documents else {
            return []
        }
        
        var expiringDocs: [String] = []
        
        if let insurance = documents.insurance, insurance.daysUntilExpiry <= 30 && !insurance.isExpired {
            expiringDocs.append("Сақтандыру")
        }
        
        if let license = documents.driverLicense, license.daysUntilExpiry <= 30 && !license.isExpired {
            expiringDocs.append("Жүргізуші куәлігі")
        }
        
        if let registration = documents.vehicleRegistration, registration.daysUntilExpiry <= 30 && !registration.isExpired {
            expiringDocs.append("Техпаспорт")
        }
        
        if let inspection = documents.technicalInspection, inspection.daysUntilExpiry <= 30 && !inspection.isExpired {
            expiringDocs.append("Техосмотр")
        }
        
        return expiringDocs
    }
    
    // MARK: - Verify All Documents
    
    func areAllDocumentsValid(vehicleInfo: VehicleInfo?) -> Bool {
        guard let documents = vehicleInfo?.documents else {
            return false
        }
        
        let allDocuments = [
            documents.insurance,
            documents.driverLicense,
            documents.vehicleRegistration,
            documents.technicalInspection
        ]
        
        // Проверяем, что все документы существуют и не истекли
        return allDocuments.allSatisfy { doc in
            guard let document = doc else { return false }
            return !document.isExpired
        }
    }
    
    // MARK: - Helper Methods
    
    private func documentsToDict(_ documents: VehicleDocuments) -> [String: Any] {
        var dict: [String: Any] = [:]
        
        if let insurance = documents.insurance {
            dict["insurance"] = documentInfoToDict(insurance)
        }
        
        if let license = documents.driverLicense {
            dict["driverLicense"] = documentInfoToDict(license)
        }
        
        if let registration = documents.vehicleRegistration {
            dict["vehicleRegistration"] = documentInfoToDict(registration)
        }
        
        if let inspection = documents.technicalInspection {
            dict["technicalInspection"] = documentInfoToDict(inspection)
        }
        
        return dict
    }
    
    private func documentInfoToDict(_ doc: DocumentInfo) -> [String: Any] {
        var dict: [String: Any] = [
            "number": doc.number,
            "expiryDate": Timestamp(date: doc.expiryDate),
            "isVerified": doc.isVerified
        ]
        
        if let fileURL = doc.fileURL {
            dict["fileURL"] = fileURL
        }
        
        if let uploadDate = doc.uploadDate {
            dict["uploadDate"] = Timestamp(date: uploadDate)
        }
        
        return dict
    }
}


