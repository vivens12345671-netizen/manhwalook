import Foundation
import WasmInterpreter

// MARK: - Aidoku WASM Runtime
/// Executes Aidoku-compatible WASM sources
/// Requires WasmInterpreter package: https://github.com/shareup/wasm-interpreter-apple.git

@MainActor
class AidokuWasmRuntime: ObservableObject {
    static let shared = AidokuWasmRuntime()
    
    // MARK: - Memory Management
    private var stdDescriptors: [Int32: WasmStdValue] = [:]
    private var stdDescriptorPointer: Int32 = 3  // Start after stdin/stdout/stderr
    
    private var requestObjects: [Int32: WasmRequestObject] = [:]
    private var requestObjectPointer: Int32 = 0
    
    private var jsonObjects: [Int32: Any] = [:]
    private var jsonObjectPointer: Int32 = 0
    
    private var htmlObjects: [Int32: WasmHtmlNode] = [:]
    private var htmlObjectPointer: Int32 = 0
    
    // MARK: - Current State
    private var currentSourceId: String?
    private var currentBaseURL: String?
    
    private var currentInterpreter: WasmInterpreter?
    
    // MARK: - Initialization
    private init() {}
    
    // MARK: - Check if WASM runtime is available
    var isWasmRuntimeAvailable: Bool {
        return true
    }
    
    // MARK: - Reset State
    private func resetState() {
        stdDescriptors.removeAll()
        stdDescriptorPointer = 3
        requestObjects.removeAll()
        requestObjectPointer = 0
        jsonObjects.removeAll()
        jsonObjectPointer = 0
        htmlObjects.removeAll()
        htmlObjectPointer = 0
    }
    
    // MARK: - Load Source
    
    func loadSource(wasmPath: String, sourceId: String, baseURL: String?) throws -> WasmInterpreter {
        resetState()
        currentSourceId = sourceId
        currentBaseURL = baseURL
        
        let wasmData = try Data(contentsOf: URL(fileURLWithPath: wasmPath))
        let interpreter = try WasmInterpreter(module: [UInt8](wasmData))
        
        // Import all host functions
        try importHostFunctions(interpreter: interpreter)
        
        currentInterpreter = interpreter
        return interpreter
    }
    
    // MARK: - Import Host Functions
    private func importHostFunctions(interpreter: WasmInterpreter) throws {
        // Standard library functions
        try importStdFunctions(interpreter: interpreter)
        
        // Network functions
        try importNetworkFunctions(interpreter: interpreter)
        
        // JSON functions
        try importJsonFunctions(interpreter: interpreter)
        
        // HTML functions
        try importHtmlFunctions(interpreter: interpreter)
        
        // Defaults/Settings functions
        try importDefaultsFunctions(interpreter: interpreter)
        
        // Aidoku-specific functions
        try importAidokuFunctions(interpreter: interpreter)
    }
    
    
    // MARK: - Execute Source Functions
    func getMangaList(wasmPath: String, sourceId: String, baseURL: String?, filters: [[String: Any]], page: Int) async throws -> [AidokuManga] {
        
        let interpreter = try loadSource(wasmPath: wasmPath, sourceId: sourceId, baseURL: baseURL)
        
        // Create filter array descriptor
        let filterDescriptor = createJsonDescriptor(filters)
        
        // Call get_manga_list
        let resultDescriptor: Int32 = try interpreter.call("get_manga_list", filterDescriptor, Int32(page))
        
        // Parse result
        guard let result = jsonObjects[resultDescriptor] as? [String: Any],
              let mangaArray = result["manga"] as? [[String: Any]] else {
            return []
        }
        
        return mangaArray.compactMap { parseManga(from: $0) }
        
        
    }
    
    func getMangaListing(wasmPath: String, sourceId: String, baseURL: String?, listingName: String, page: Int) async throws -> [AidokuManga] {
        
        let interpreter = try loadSource(wasmPath: wasmPath, sourceId: sourceId, baseURL: baseURL)
        
        // Create listing object
        let listingObj: [String: Any] = ["name": listingName]
        let listingDescriptor = createJsonDescriptor(listingObj)
        
        // Call get_manga_listing
        let resultDescriptor: Int32 = try interpreter.call("get_manga_listing", listingDescriptor, Int32(page))
        
        // Parse result
        guard let result = jsonObjects[resultDescriptor] as? [String: Any],
              let mangaArray = result["manga"] as? [[String: Any]] else {
            return []
        }
        
        return mangaArray.compactMap { parseManga(from: $0) }
        
        
    }
    
    func getMangaDetails(wasmPath: String, sourceId: String, baseURL: String?, mangaId: String) async throws -> AidokuManga? {
        
        let interpreter = try loadSource(wasmPath: wasmPath, sourceId: sourceId, baseURL: baseURL)
        
        // Create manga ID descriptor
        let idDescriptor = createStringDescriptor(mangaId)
        
        // Call get_manga_details
        let resultDescriptor: Int32 = try interpreter.call("get_manga_details", idDescriptor)
        
        // Parse result
        guard let result = jsonObjects[resultDescriptor] as? [String: Any] else {
            return nil
        }
        
        return parseManga(from: result)
        
        
    }
    
    func getChapterList(wasmPath: String, sourceId: String, baseURL: String?, mangaId: String) async throws -> [AidokuChapter] {
        
        let interpreter = try loadSource(wasmPath: wasmPath, sourceId: sourceId, baseURL: baseURL)
        
        // Create manga ID descriptor
        let idDescriptor = createStringDescriptor(mangaId)
        
        // Call get_chapter_list
        let resultDescriptor: Int32 = try interpreter.call("get_chapter_list", idDescriptor)
        
        // Parse result
        guard let chapters = jsonObjects[resultDescriptor] as? [[String: Any]] else {
            return []
        }
        
        return chapters.compactMap { parseChapter(from: $0) }
        
        
    }
    
    func getPageList(wasmPath: String, sourceId: String, baseURL: String?, mangaId: String, chapterId: String) async throws -> [AidokuPage] {
        
        let interpreter = try loadSource(wasmPath: wasmPath, sourceId: sourceId, baseURL: baseURL)
        
        // Create manga ID and chapter ID descriptors
        let mangaIdDescriptor = createStringDescriptor(mangaId)
        let chapterIdDescriptor = createStringDescriptor(chapterId)
        
        // Call get_page_list
        let resultDescriptor: Int32 = try interpreter.call("get_page_list", mangaIdDescriptor, chapterIdDescriptor)
        
        // Parse result
        guard let pages = jsonObjects[resultDescriptor] as? [[String: Any]] else {
            return []
        }
        
        return pages.enumerated().compactMap { index, pageData in
            parsePage(from: pageData, index: index)
        }
        
        
    }
    
    // MARK: - Helper Functions
    func createStringDescriptor(_ string: String) -> Int32 {
        let descriptor = stdDescriptorPointer
        stdDescriptorPointer += 1
        stdDescriptors[descriptor] = .string(string)
        return descriptor
    }
    
    func createJsonDescriptor(_ value: Any) -> Int32 {
        let descriptor = jsonObjectPointer
        jsonObjectPointer += 1
        jsonObjects[descriptor] = value
        return descriptor
    }
    
    func createArrayDescriptor(_ array: [WasmStdValue]) -> Int32 {
        let descriptor = stdDescriptorPointer
        stdDescriptorPointer += 1
        stdDescriptors[descriptor] = .array(array)
        return descriptor
    }
    
    private func parseManga(from dict: [String: Any]) -> AidokuManga? {
        guard let id = dict["id"] as? String,
              let title = dict["title"] as? String else {
            return nil
        }
        
        return AidokuManga(
            id: id,
            title: title,
            author: dict["author"] as? String,
            artist: dict["artist"] as? String,
            description: dict["description"] as? String,
            tags: dict["tags"] as? [String],
            cover: dict["cover"] as? String,
            url: dict["url"] as? String,
            status: (dict["status"] as? Int).flatMap { MangaStatus(rawValue: $0) },
            nsfw: dict["nsfw"] as? Int,
            viewer: dict["viewer"] as? Int
        )
    }
    
    private func parseChapter(from dict: [String: Any]) -> AidokuChapter? {
        guard let id = dict["id"] as? String else {
            return nil
        }
        
        return AidokuChapter(
            id: id,
            title: dict["title"] as? String,
            scanlator: dict["scanlator"] as? String,
            lang: dict["lang"] as? String,
            chapter: (dict["chapter"] as? Double).map { Float($0) },
            volume: (dict["volume"] as? Double).map { Float($0) },
            dateUpload: dict["dateUpload"] as? Double,
            url: dict["url"] as? String
        )
    }
    
    private func parsePage(from dict: [String: Any], index: Int) -> AidokuPage {
        return AidokuPage(
            index: dict["index"] as? Int ?? index,
            url: dict["url"] as? String,
            base64: dict["base64"] as? String,
            text: dict["text"] as? String
        )
    }
    
    // MARK: - Host Function Implementations
    
    
    // MARK: Standard Library Functions
    private func importStdFunctions(interpreter: WasmInterpreter) throws {
        // copy - Copy data between memory locations
        try interpreter.addImportHandler(named: "copy", namespace: "std") { [weak self] (destPtr: Int32, srcPtr: Int32, size: Int32) in
            // Memory copy handled by WASM itself usually
        }
        
        // destroy - Free a descriptor
        try interpreter.addImportHandler(named: "destroy", namespace: "std") { [weak self] (descriptor: Int32) in
            self?.stdDescriptors.removeValue(forKey: descriptor)
            self?.jsonObjects.removeValue(forKey: descriptor)
            self?.htmlObjects.removeValue(forKey: descriptor)
            self?.requestObjects.removeValue(forKey: descriptor)
        }
        
        // create_string - Create a string descriptor from WASM memory
        try interpreter.addImportHandler(named: "create_string", namespace: "std") { [weak self] (ptr: Int32, len: Int32) -> Int32 in
            guard let self = self,
                  let interpreter = self.currentInterpreter,
                  let bytes = try? interpreter.bytesFromHeap(byteOffset: Int(ptr), length: Int(len)),
                  let string = String(bytes: bytes, encoding: .utf8) else {
                return -1
            }
            return self.createStringDescriptor(string)
        }
        
        // read_string - Read string from descriptor to WASM memory
        try interpreter.addImportHandler(named: "read_string", namespace: "std") { [weak self] (descriptor: Int32, ptr: Int32) in
            guard let self = self,
                  let interpreter = self.currentInterpreter,
                  let value = self.stdDescriptors[descriptor],
                  case .string(let string) = value,
                  let data = string.data(using: .utf8) else {
                return
            }
            try? interpreter.writeToHeap(bytes: [UInt8](data), byteOffset: Int(ptr))
        }
        
        // read_string_len - Get string length
        try interpreter.addImportHandler(named: "read_string_len", namespace: "std") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[descriptor],
                  case .string(let string) = value else {
                return 0
            }
            return Int32(string.utf8.count)
        }
        
        // create_array - Create array descriptor
        try interpreter.addImportHandler(named: "create_array", namespace: "std") { [weak self] () -> Int32 in
            guard let self = self else { return -1 }
            return self.createArrayDescriptor([])
        }
        
        // array_len - Get array length
        try interpreter.addImportHandler(named: "array_len", namespace: "std") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[descriptor],
                  case .array(let array) = value else {
                return 0
            }
            return Int32(array.count)
        }
        
        // array_get - Get array element
        try interpreter.addImportHandler(named: "array_get", namespace: "std") { [weak self] (descriptor: Int32, index: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[descriptor],
                  case .array(let array) = value,
                  index >= 0 && index < array.count else {
                return -1
            }
            let newDescriptor = self.stdDescriptorPointer
            self.stdDescriptorPointer += 1
            self.stdDescriptors[newDescriptor] = array[Int(index)]
            return newDescriptor
        }
        
        // array_set - Set array element
        try interpreter.addImportHandler(named: "array_set", namespace: "std") { [weak self] (arrayDescriptor: Int32, index: Int32, valueDescriptor: Int32) in
            guard let self = self,
                  var value = self.stdDescriptors[arrayDescriptor],
                  case .array(var array) = value,
                  let item = self.stdDescriptors[valueDescriptor],
                  index >= 0 && index < array.count else {
                return
            }
            array[Int(index)] = item
            self.stdDescriptors[arrayDescriptor] = .array(array)
        }
        
        // array_append - Append to array
        try interpreter.addImportHandler(named: "array_append", namespace: "std") { [weak self] (arrayDescriptor: Int32, valueDescriptor: Int32) in
            guard let self = self,
                  var value = self.stdDescriptors[arrayDescriptor],
                  case .array(var array) = value,
                  let item = self.stdDescriptors[valueDescriptor] else {
                return
            }
            array.append(item)
            self.stdDescriptors[arrayDescriptor] = .array(array)
        }
        
        // create_object - Create object
        try interpreter.addImportHandler(named: "create_object", namespace: "std") { [weak self] () -> Int32 in
            guard let self = self else { return -1 }
            return self.createJsonDescriptor([String: Any]())
        }
        
        // object_set - Set object property
        try interpreter.addImportHandler(named: "object_set", namespace: "std") { [weak self] (objectDescriptor: Int32, keyDescriptor: Int32, valueDescriptor: Int32) in
            guard let self = self,
                  var dict = self.jsonObjects[objectDescriptor] as? [String: Any],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue else {
                return
            }
            
            if let strValue = self.stdDescriptors[valueDescriptor], case .string(let str) = strValue {
                dict[key] = str
            } else if let jsonValue = self.jsonObjects[valueDescriptor] {
                dict[key] = jsonValue
            }
            
            self.jsonObjects[objectDescriptor] = dict
        }
        
        // object_get - Get object property
        try interpreter.addImportHandler(named: "object_get", namespace: "std") { [weak self] (objectDescriptor: Int32, keyDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let dict = self.jsonObjects[objectDescriptor] as? [String: Any],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let value = dict[key] else {
                return -1
            }
            
            return self.createJsonDescriptor(value)
        }
        
        // print - Debug print
        try interpreter.addImportHandler(named: "print", namespace: "std") { [weak self] (descriptor: Int32) in
            guard let self = self else { return }
            if let value = self.stdDescriptors[descriptor], case .string(let str) = value {
                print("[WASM \(self.currentSourceId ?? "?")] \(str)")
            } else if let value = self.jsonObjects[descriptor] {
                print("[WASM \(self.currentSourceId ?? "?")] \(value)")
            }
        }
    }
    
    // MARK: Network Functions
    private func importNetworkFunctions(interpreter: WasmInterpreter) throws {
        // request_init - Initialize HTTP request
        try interpreter.addImportHandler(named: "request_init", namespace: "net") { [weak self] (methodDescriptor: Int32) -> Int32 in
            guard let self = self else { return -1 }
            let method: String
            if let value = self.stdDescriptors[methodDescriptor], case .string(let str) = value {
                method = str
            } else {
                method = "GET"
            }
            
            let descriptor = self.requestObjectPointer
            self.requestObjectPointer += 1
            self.requestObjects[descriptor] = WasmRequestObject(method: method)
            return descriptor
        }
        
        // request_set_url - Set request URL
        try interpreter.addImportHandler(named: "request_set_url", namespace: "net") { [weak self] (requestDescriptor: Int32, urlDescriptor: Int32) in
            guard let self = self,
                  var request = self.requestObjects[requestDescriptor],
                  let value = self.stdDescriptors[urlDescriptor],
                  case .string(var url) = value else {
                return
            }
            
            // Handle relative URLs
            if !url.hasPrefix("http"), let baseURL = self.currentBaseURL {
                if url.hasPrefix("/") {
                    url = baseURL + url
                } else {
                    url = baseURL + "/" + url
                }
            }
            
            request.url = url
            self.requestObjects[requestDescriptor] = request
        }
        
        // request_set_header - Set request header
        try interpreter.addImportHandler(named: "request_set_header", namespace: "net") { [weak self] (requestDescriptor: Int32, keyDescriptor: Int32, valueDescriptor: Int32) in
            guard let self = self,
                  var request = self.requestObjects[requestDescriptor],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let valValue = self.stdDescriptors[valueDescriptor],
                  case .string(let value) = valValue else {
                return
            }
            request.headers[key] = value
            self.requestObjects[requestDescriptor] = request
        }
        
        // request_set_body - Set request body
        try interpreter.addImportHandler(named: "request_set_body", namespace: "net") { [weak self] (requestDescriptor: Int32, bodyDescriptor: Int32) in
            guard let self = self,
                  var request = self.requestObjects[requestDescriptor],
                  let value = self.stdDescriptors[bodyDescriptor],
                  case .string(let body) = value else {
                return
            }
            request.body = body.data(using: .utf8)
            self.requestObjects[requestDescriptor] = request
        }
        
        // request_set_method - Set request method
        try interpreter.addImportHandler(named: "request_set_method", namespace: "net") { [weak self] (requestDescriptor: Int32, methodDescriptor: Int32) in
            guard let self = self,
                  var request = self.requestObjects[requestDescriptor],
                  let value = self.stdDescriptors[methodDescriptor],
                  case .string(let method) = value else {
                return
            }
            request.method = method
            self.requestObjects[requestDescriptor] = request
        }
        
        // request_send - Send request (synchronous)
        try interpreter.addImportHandler(named: "request_send", namespace: "net") { [weak self] (requestDescriptor: Int32) in
            guard let self = self,
                  var request = self.requestObjects[requestDescriptor],
                  let urlString = request.url,
                  let url = URL(string: urlString) else {
                return
            }
            
            var urlRequest = URLRequest(url: url)
            urlRequest.httpMethod = request.method
            urlRequest.httpBody = request.body
            urlRequest.timeoutInterval = 30
            
            for (key, value) in request.headers {
                urlRequest.setValue(value, forHTTPHeaderField: key)
            }
            
            // Add default headers if not set
            if urlRequest.value(forHTTPHeaderField: "User-Agent") == nil {
                urlRequest.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            }
            
            // Synchronous request
            let semaphore = DispatchSemaphore(value: 0)
            
            URLSession.shared.dataTask(with: urlRequest) { data, response, error in
                if let data = data {
                    request.responseData = data
                }
                if let httpResponse = response as? HTTPURLResponse {
                    request.statusCode = httpResponse.statusCode
                    request.responseHeaders = httpResponse.allHeaderFields as? [String: String] ?? [:]
                }
                semaphore.signal()
            }.resume()
            
            _ = semaphore.wait(timeout: .now() + 30)
            self.requestObjects[requestDescriptor] = request
        }
        
        // request_close - Close request
        try interpreter.addImportHandler(named: "request_close", namespace: "net") { [weak self] (requestDescriptor: Int32) in
            self?.requestObjects.removeValue(forKey: requestDescriptor)
        }
        
        // get_data - Get response data
        try interpreter.addImportHandler(named: "get_data", namespace: "net") { [weak self] (requestDescriptor: Int32, ptr: Int32) in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor],
                  let data = request.responseData,
                  let interpreter = self.currentInterpreter else {
                return
            }
            try? interpreter.writeToHeap(bytes: [UInt8](data), byteOffset: Int(ptr))
        }
        
        // get_data_size - Get response data size
        try interpreter.addImportHandler(named: "get_data_size", namespace: "net") { [weak self] (requestDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor],
                  let data = request.responseData else {
                return 0
            }
            return Int32(data.count)
        }
        
        // json - Get JSON response
        try interpreter.addImportHandler(named: "json", namespace: "net") { [weak self] (requestDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor],
                  let data = request.responseData,
                  let json = try? JSONSerialization.jsonObject(with: data) else {
                return -1
            }
            return self.createJsonDescriptor(json)
        }
        
        // html - Get HTML response
        try interpreter.addImportHandler(named: "html", namespace: "net") { [weak self] (requestDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor],
                  let data = request.responseData,
                  let html = String(data: data, encoding: .utf8) else {
                return -1
            }
            
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = WasmHtmlNode(html: html, baseURL: self.currentBaseURL)
            return descriptor
        }
        
        // get_header - Get response header
        try interpreter.addImportHandler(named: "get_header", namespace: "net") { [weak self] (requestDescriptor: Int32, keyDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let value = request.responseHeaders[key] else {
                return -1
            }
            return self.createStringDescriptor(value)
        }
        
        // get_status_code - Get response status code
        try interpreter.addImportHandler(named: "get_status_code", namespace: "net") { [weak self] (requestDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let request = self.requestObjects[requestDescriptor] else {
                return 0
            }
            return Int32(request.statusCode)
        }
        
        // set_rate_limit
        try interpreter.addImportHandler(named: "set_rate_limit", namespace: "net") { (requestsPerPeriod: Int32) in
            // Rate limiting - can be implemented if needed
        }
        
        // set_rate_limit_period
        try interpreter.addImportHandler(named: "set_rate_limit_period", namespace: "net") { (periodMs: Int32) in
            // Rate limiting - can be implemented if needed
        }
    }
    
    // MARK: JSON Functions
    private func importJsonFunctions(interpreter: WasmInterpreter) throws {
        // parse - Parse JSON string
        try interpreter.addImportHandler(named: "parse", namespace: "json") { [weak self] (stringDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[stringDescriptor],
                  case .string(let jsonString) = value,
                  let data = jsonString.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) else {
                return -1
            }
            return self.createJsonDescriptor(json)
        }
        
        // typeof - Get JSON value type
        try interpreter.addImportHandler(named: "typeof", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.jsonObjects[descriptor] else {
                return 0 // null
            }
            
            switch value {
            case is NSNull: return 0          // null
            case is Bool: return 1            // bool
            case is Int, is Double, is Float: return 2  // number
            case is String: return 3          // string
            case is [Any]: return 4           // array
            case is [String: Any]: return 5   // object
            default: return 0
            }
        }
        
        // as_string - Get as string
        try interpreter.addImportHandler(named: "as_string", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self else { return -1 }
            if let value = self.jsonObjects[descriptor] as? String {
                return self.createStringDescriptor(value)
            }
            // Try to convert other types to string
            if let value = self.jsonObjects[descriptor] {
                return self.createStringDescriptor("\(value)")
            }
            return -1
        }
        
        // as_int - Get as integer
        try interpreter.addImportHandler(named: "as_int", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self else { return 0 }
            if let value = self.jsonObjects[descriptor] as? Int {
                return Int32(value)
            } else if let value = self.jsonObjects[descriptor] as? Double {
                return Int32(value)
            } else if let value = self.jsonObjects[descriptor] as? String, let intVal = Int(value) {
                return Int32(intVal)
            }
            return 0
        }
        
        // as_float - Get as float
        try interpreter.addImportHandler(named: "as_float", namespace: "json") { [weak self] (descriptor: Int32) -> Float32 in
            guard let self = self else { return 0 }
            if let value = self.jsonObjects[descriptor] as? Double {
                return Float32(value)
            } else if let value = self.jsonObjects[descriptor] as? Int {
                return Float32(value)
            } else if let value = self.jsonObjects[descriptor] as? String, let floatVal = Float(value) {
                return floatVal
            }
            return 0
        }
        
        // as_bool - Get as boolean
        try interpreter.addImportHandler(named: "as_bool", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self else { return 0 }
            if let value = self.jsonObjects[descriptor] as? Bool {
                return value ? 1 : 0
            }
            return 0
        }
        
        // as_array - Get as array
        try interpreter.addImportHandler(named: "as_array", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let _ = self.jsonObjects[descriptor] as? [Any] else {
                return -1
            }
            return descriptor
        }
        
        // as_object - Get as object
        try interpreter.addImportHandler(named: "as_object", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let _ = self.jsonObjects[descriptor] as? [String: Any] else {
                return -1
            }
            return descriptor
        }
        
        // array_get - Get array element
        try interpreter.addImportHandler(named: "array_get", namespace: "json") { [weak self] (descriptor: Int32, index: Int32) -> Int32 in
            guard let self = self,
                  let array = self.jsonObjects[descriptor] as? [Any],
                  index >= 0 && index < array.count else {
                return -1
            }
            return self.createJsonDescriptor(array[Int(index)])
        }
        
        // array_len - Get array length
        try interpreter.addImportHandler(named: "array_len", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let array = self.jsonObjects[descriptor] as? [Any] else {
                return 0
            }
            return Int32(array.count)
        }
        
        // object_get - Get object property
        try interpreter.addImportHandler(named: "object_get", namespace: "json") { [weak self] (descriptor: Int32, keyDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let dict = self.jsonObjects[descriptor] as? [String: Any],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let value = dict[key] else {
                return -1
            }
            return self.createJsonDescriptor(value)
        }
        
        // object_keys - Get object keys
        try interpreter.addImportHandler(named: "object_keys", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let dict = self.jsonObjects[descriptor] as? [String: Any] else {
                return -1
            }
            return self.createJsonDescriptor(Array(dict.keys))
        }
        
        // object_values - Get object values
        try interpreter.addImportHandler(named: "object_values", namespace: "json") { [weak self] (descriptor: Int32) -> Int32 in
            guard let self = self,
                  let dict = self.jsonObjects[descriptor] as? [String: Any] else {
                return -1
            }
            return self.createJsonDescriptor(Array(dict.values))
        }
        
        // object_has - Check if object has key
        try interpreter.addImportHandler(named: "object_has", namespace: "json") { [weak self] (descriptor: Int32, keyDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let dict = self.jsonObjects[descriptor] as? [String: Any],
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue else {
                return 0
            }
            return dict[key] != nil ? 1 : 0
        }
    }
    
    // MARK: HTML Functions
    private func importHtmlFunctions(interpreter: WasmInterpreter) throws {
        // parse - Parse HTML string
        try interpreter.addImportHandler(named: "parse", namespace: "html") { [weak self] (stringDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[stringDescriptor],
                  case .string(let html) = value else {
                return -1
            }
            
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = WasmHtmlNode(html: html, baseURL: self.currentBaseURL)
            return descriptor
        }
        
        // parse_fragment - Parse HTML fragment
        try interpreter.addImportHandler(named: "parse_fragment", namespace: "html") { [weak self] (stringDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let value = self.stdDescriptors[stringDescriptor],
                  case .string(let html) = value else {
                return -1
            }
            
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = WasmHtmlNode(html: html, baseURL: self.currentBaseURL)
            return descriptor
        }
        
        // select - CSS selector
        try interpreter.addImportHandler(named: "select", namespace: "html") { [weak self] (nodeDescriptor: Int32, selectorDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let selectorValue = self.stdDescriptors[selectorDescriptor],
                  case .string(let selector) = selectorValue else {
                return -1
            }
            
            let results = node.select(selector)
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = WasmHtmlNode(nodes: results)
            return descriptor
        }
        
        // attr - Get attribute
        try interpreter.addImportHandler(named: "attr", namespace: "html") { [weak self] (nodeDescriptor: Int32, attrDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let attrValue = self.stdDescriptors[attrDescriptor],
                  case .string(let attr) = attrValue else {
                return -1
            }
            
            if let value = node.attr(attr) {
                return self.createStringDescriptor(value)
            }
            return -1
        }
        
        // text - Get text content
        try interpreter.addImportHandler(named: "text", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.text())
        }
        
        // own_text - Get own text content
        try interpreter.addImportHandler(named: "own_text", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.ownText())
        }
        
        // data - Get data content
        try interpreter.addImportHandler(named: "data", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.data())
        }
        
        // html - Get inner HTML
        try interpreter.addImportHandler(named: "html", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.innerHTML())
        }
        
        // outer_html - Get outer HTML
        try interpreter.addImportHandler(named: "outer_html", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.outerHTML())
        }
        
        // id - Get id
        try interpreter.addImportHandler(named: "id", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let id = node.attr("id") else {
                return -1
            }
            return self.createStringDescriptor(id)
        }
        
        // tag_name - Get tag name
        try interpreter.addImportHandler(named: "tag_name", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            return self.createStringDescriptor(node.tagName())
        }
        
        // class_name - Get class name
        try interpreter.addImportHandler(named: "class_name", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let className = node.attr("class") else {
                return -1
            }
            return self.createStringDescriptor(className)
        }
        
        // has_class - Check if has class
        try interpreter.addImportHandler(named: "has_class", namespace: "html") { [weak self] (nodeDescriptor: Int32, classDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let classValue = self.stdDescriptors[classDescriptor],
                  case .string(let className) = classValue,
                  let classes = node.attr("class") else {
                return 0
            }
            return classes.contains(className) ? 1 : 0
        }
        
        // first - Get first element
        try interpreter.addImportHandler(named: "first", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let first = node.first() else {
                return -1
            }
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = first
            return descriptor
        }
        
        // last - Get last element
        try interpreter.addImportHandler(named: "last", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let last = node.last() else {
                return -1
            }
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = last
            return descriptor
        }
        
        // array_len - Get array length
        try interpreter.addImportHandler(named: "array_len", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return 0
            }
            return Int32(node.count)
        }
        
        // array_get - Get array element
        try interpreter.addImportHandler(named: "array_get", namespace: "html") { [weak self] (nodeDescriptor: Int32, index: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor],
                  let element = node.get(Int(index)) else {
                return -1
            }
            let descriptor = self.htmlObjectPointer
            self.htmlObjectPointer += 1
            self.htmlObjects[descriptor] = element
            return descriptor
        }
        
        // body - Get body element
        try interpreter.addImportHandler(named: "body", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let node = self.htmlObjects[nodeDescriptor] else {
                return -1
            }
            let bodyResults = node.select("body")
            if let body = bodyResults.first {
                let descriptor = self.htmlObjectPointer
                self.htmlObjectPointer += 1
                self.htmlObjects[descriptor] = body
                return descriptor
            }
            return nodeDescriptor
        }
        
        // close - Close descriptor
        try interpreter.addImportHandler(named: "close", namespace: "html") { [weak self] (nodeDescriptor: Int32) in
            self?.htmlObjects.removeValue(forKey: nodeDescriptor)
        }
        
        // base_uri - Get base URI
        try interpreter.addImportHandler(named: "base_uri", namespace: "html") { [weak self] (nodeDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let baseURL = self.currentBaseURL else {
                return -1
            }
            return self.createStringDescriptor(baseURL)
        }
    }
    
    // MARK: Defaults Functions
    private func importDefaultsFunctions(interpreter: WasmInterpreter) throws {
        // get - Get default value
        try interpreter.addImportHandler(named: "get", namespace: "defaults") { [weak self] (keyDescriptor: Int32) -> Int32 in
            guard let self = self,
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let sourceId = self.currentSourceId else {
                return -1
            }
            
            let fullKey = "source.\(sourceId).\(key)"
            if let value = UserDefaults.standard.string(forKey: fullKey) {
                return self.createStringDescriptor(value)
            }
            return -1
        }
        
        // set - Set default value
        try interpreter.addImportHandler(named: "set", namespace: "defaults") { [weak self] (keyDescriptor: Int32, valueDescriptor: Int32) in
            guard let self = self,
                  let keyValue = self.stdDescriptors[keyDescriptor],
                  case .string(let key) = keyValue,
                  let sourceId = self.currentSourceId else {
                return
            }
            
            let fullKey = "source.\(sourceId).\(key)"
            
            if let strValue = self.stdDescriptors[valueDescriptor], case .string(let str) = strValue {
                UserDefaults.standard.set(str, forKey: fullKey)
            } else if let value = self.jsonObjects[valueDescriptor] {
                if let data = try? JSONSerialization.data(withJSONObject: value),
                   let string = String(data: data, encoding: .utf8) {
                    UserDefaults.standard.set(string, forKey: fullKey)
                }
            }
        }
    }
    
    // MARK: Aidoku-specific Functions
    private func importAidokuFunctions(interpreter: WasmInterpreter) throws {
        // create_manga - Create manga result object
        try interpreter.addImportHandler(named: "create_manga", namespace: "aidoku") { [weak self] () -> Int32 in
            guard let self = self else { return -1 }
            return self.createJsonDescriptor([String: Any]())
        }
        
        // create_manga_result - Create manga page result
        try interpreter.addImportHandler(named: "create_manga_result", namespace: "aidoku") { [weak self] (mangaArrayDescriptor: Int32, hasMore: Int32) -> Int32 in
            guard let self = self,
                  let manga = self.jsonObjects[mangaArrayDescriptor] else {
                return -1
            }
            let result: [String: Any] = [
                "manga": manga,
                "hasMore": hasMore == 1
            ]
            return self.createJsonDescriptor(result)
        }
        
        // create_chapter - Create chapter object
        try interpreter.addImportHandler(named: "create_chapter", namespace: "aidoku") { [weak self] () -> Int32 in
            guard let self = self else { return -1 }
            return self.createJsonDescriptor([String: Any]())
        }
        
        // create_page - Create page object
        try interpreter.addImportHandler(named: "create_page", namespace: "aidoku") { [weak self] () -> Int32 in
            guard let self = self else { return -1 }
            return self.createJsonDescriptor([String: Any]())
        }
    }
    
    
}

// MARK: - Helper Types
enum WasmStdValue {
    case string(String)
    case array([WasmStdValue])
    case data(Data)
    case int(Int)
    case float(Float)
    case bool(Bool)
    case null
}

struct WasmRequestObject {
    var method: String
    var url: String?
    var headers: [String: String] = [:]
    var body: Data?
    var responseData: Data?
    var responseHeaders: [String: String] = [:]
    var statusCode: Int = 0
}

// MARK: - Simple HTML Parser
class WasmHtmlNode {
    private var html: String
    private var nodes: [WasmHtmlNode] = []
    private var baseURL: String?
    
    init(html: String, baseURL: String? = nil) {
        self.html = html
        self.baseURL = baseURL
    }
    
    init(nodes: [WasmHtmlNode]) {
        self.html = ""
        self.nodes = nodes
    }
    
    var count: Int {
        return nodes.isEmpty ? 1 : nodes.count
    }
    
    func get(_ index: Int) -> WasmHtmlNode? {
        if nodes.isEmpty {
            return index == 0 ? self : nil
        }
        guard index >= 0 && index < nodes.count else { return nil }
        return nodes[index]
    }
    
    func first() -> WasmHtmlNode? {
        return nodes.isEmpty ? self : nodes.first
    }
    
    func last() -> WasmHtmlNode? {
        return nodes.isEmpty ? self : nodes.last
    }
    
    func select(_ selector: String) -> [WasmHtmlNode] {
        var results: [WasmHtmlNode] = []
        
        // Parse complex selectors (simplified)
        let parts = selector.components(separatedBy: " ")
        var currentHtml = html
        
        for part in parts {
            let partResults = selectSingle(part, in: currentHtml)
            if let first = partResults.first {
                currentHtml = first.html
            }
            if part == parts.last {
                results = partResults
            }
        }
        
        return results
    }
    
    private func selectSingle(_ selector: String, in html: String) -> [WasmHtmlNode] {
        var results: [WasmHtmlNode] = []
        
        // Handle class selector
        if selector.hasPrefix(".") {
            let className = String(selector.dropFirst())
            let pattern = #"<([a-zA-Z0-9]+)[^>]*class\s*=\s*["'][^"']*\b"# + NSRegularExpression.escapedPattern(for: className) + #"\b[^"']*["'][^>]*>([\s\S]*?)</\1>"#
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(html.startIndex..., in: html)
                let matches = regex.matches(in: html, options: [], range: range)
                for match in matches {
                    if let matchRange = Range(match.range, in: html) {
                        results.append(WasmHtmlNode(html: String(html[matchRange]), baseURL: baseURL))
                    }
                }
            }
        }
        // Handle ID selector
        else if selector.hasPrefix("#") {
            let id = String(selector.dropFirst())
            let pattern = #"<([a-zA-Z0-9]+)[^>]*id\s*=\s*["']"# + NSRegularExpression.escapedPattern(for: id) + #"["'][^>]*>([\s\S]*?)</\1>"#
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(html.startIndex..., in: html)
                if let match = regex.firstMatch(in: html, options: [], range: range),
                   let matchRange = Range(match.range, in: html) {
                    results.append(WasmHtmlNode(html: String(html[matchRange]), baseURL: baseURL))
                }
            }
        }
        // Handle attribute selector [attr="value"]
        else if selector.contains("[") && selector.contains("]") {
            if let attrMatch = selector.range(of: #"\[([^=\]]+)(?:=["']([^"']+)["'])?\]"#, options: .regularExpression) {
                let attrPart = String(selector[attrMatch])
                let tagPart = String(selector[..<attrMatch.lowerBound])
                
                // Extract attribute name and value
                if let attrRegex = try? NSRegularExpression(pattern: #"\[([^=\]]+)(?:=["']([^"']+)["'])?\]"#),
                   let attrResult = attrRegex.firstMatch(in: attrPart, range: NSRange(attrPart.startIndex..., in: attrPart)) {
                    let attrName = attrResult.numberOfRanges > 1 ? String(attrPart[Range(attrResult.range(at: 1), in: attrPart)!]) : ""
                    let attrValue = attrResult.numberOfRanges > 2 && attrResult.range(at: 2).location != NSNotFound ? String(attrPart[Range(attrResult.range(at: 2), in: attrPart)!]) : nil
                    
                    var pattern: String
                    if let value = attrValue {
                        pattern = #"<"# + (tagPart.isEmpty ? "[a-zA-Z0-9]+" : NSRegularExpression.escapedPattern(for: tagPart)) + #"[^>]*"# + NSRegularExpression.escapedPattern(for: attrName) + #"\s*=\s*["']"# + NSRegularExpression.escapedPattern(for: value) + #"["'][^>]*>[\s\S]*?</[^>]+>"#
                    } else {
                        pattern = #"<"# + (tagPart.isEmpty ? "[a-zA-Z0-9]+" : NSRegularExpression.escapedPattern(for: tagPart)) + #"[^>]*"# + NSRegularExpression.escapedPattern(for: attrName) + #"[^>]*>[\s\S]*?</[^>]+>"#
                    }
                    
                    if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                        let range = NSRange(html.startIndex..., in: html)
                        let matches = regex.matches(in: html, options: [], range: range)
                        for match in matches {
                            if let matchRange = Range(match.range, in: html) {
                                results.append(WasmHtmlNode(html: String(html[matchRange]), baseURL: baseURL))
                            }
                        }
                    }
                }
            }
        }
        // Handle tag selector
        else {
            let tag = selector.components(separatedBy: CharacterSet(charactersIn: ".#[ ")).first ?? selector
            if !tag.isEmpty {
                let pattern = #"<"# + NSRegularExpression.escapedPattern(for: tag) + #"[^>]*>[\s\S]*?</"# + NSRegularExpression.escapedPattern(for: tag) + #">"#
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                    let range = NSRange(html.startIndex..., in: html)
                    let matches = regex.matches(in: html, options: [], range: range)
                    for match in matches {
                        if let matchRange = Range(match.range, in: html) {
                            results.append(WasmHtmlNode(html: String(html[matchRange]), baseURL: baseURL))
                        }
                    }
                }
            }
        }
        
        return results
    }
    
    func attr(_ name: String) -> String? {
        let pattern = NSRegularExpression.escapedPattern(for: name) + #"\s*=\s*["']([^"']*)["']"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let valueRange = Range(match.range(at: 1), in: html) {
            var value = String(html[valueRange])
            
            // Handle relative URLs for src and href
            if (name == "src" || name == "href") && !value.hasPrefix("http") && !value.hasPrefix("data:") {
                if let baseURL = baseURL {
                    if value.hasPrefix("//") {
                        value = "https:" + value
                    } else if value.hasPrefix("/") {
                        value = baseURL + value
                    } else {
                        value = baseURL + "/" + value
                    }
                }
            }
            
            return value
        }
        return nil
    }
    
    func text() -> String {
        // Remove all HTML tags
        let pattern = "<[^>]+>"
        if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
            let range = NSRange(html.startIndex..., in: html)
            return regex.stringByReplacingMatches(in: html, options: [], range: range, withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&#x27;", with: "'")
                .replacingOccurrences(of: "&#x2F;", with: "/")
        }
        return html
    }
    
    func ownText() -> String {
        // Get only direct text content (simplified - same as text for now)
        return text()
    }
    
    func data() -> String {
        return html
    }
    
    func innerHTML() -> String {
        // Extract content between opening and closing tags
        let pattern = #"<[^>]+>([\s\S]*)</[^>]+>"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: []),
           let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let contentRange = Range(match.range(at: 1), in: html) {
            return String(html[contentRange])
        }
        return html
    }
    
    func outerHTML() -> String {
        return html
    }
    
    func tagName() -> String {
        let pattern = #"<([a-zA-Z0-9]+)"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: []),
           let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let tagRange = Range(match.range(at: 1), in: html) {
            return String(html[tagRange]).lowercased()
        }
        return ""
    }
}
