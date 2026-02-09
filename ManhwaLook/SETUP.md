# ManhwaLook - Aidoku Extension Support

## Overview

ManhwaLook supports Aidoku-compatible extensions (.aix files) for browsing manga from various sources. The app can run WASM-based extensions natively or use built-in native implementations for select sources.

## Required Swift Packages

Add these dependencies to your Xcode project:

### 1. ZIPFoundation (Required)
Used for extracting .aix extension packages.

```
https://github.com/weichsel/ZIPFoundation.git
```

Version: 0.9.0 or later

### 2. WasmInterpreter (Required for WASM sources)
Enables running WASM-based Aidoku extensions natively.

**Option A - AidokuRunner (Recommended)**
```
https://github.com/Aidoku/AidokuRunner.git
```

**Option B - WasmInterpreter**
```
https://github.com/shareup/wasm-interpreter-apple.git
```

Version: 0.5.3 or later

## How to Add SPM Dependencies in Xcode

1. Open your project in Xcode
2. Go to File → Add Package Dependencies...
3. Enter the package URL
4. Click "Add Package"
5. Select the target to add the dependency to

## Architecture

### Source Manager (`SourceManager.swift`)
Handles:
- Repository management (add/remove source lists)
- Fetching available sources from repositories
- Installing/uninstalling extensions (.aix files)
- Tracking installed sources
- Extracting WASM files from packages

### WASM Runtime (`AidokuWasmRuntime.swift`)
Handles:
- Loading and executing WASM modules
- Providing host functions required by Aidoku sources:
  - `std` namespace: String/array/object creation and manipulation
  - `net` namespace: HTTP requests
  - `json` namespace: JSON parsing and manipulation
  - `html` namespace: HTML parsing with CSS selectors
  - `defaults` namespace: Persistent storage per source
  - `aidoku` namespace: Manga/chapter/page object creation

### Source Router (`WasmSourceRuntime.swift`)
Handles:
- Routing requests to appropriate source implementation
- Native implementations for MangaDex and AsuraScans as fallback
- WASM execution for installed sources

### Views
- `ExtensionsView.swift` - Browse and install extensions
- `BrowseView.swift` - Browse content from installed sources

## Default Repository

The app comes pre-configured with the Aidoku Community Sources repository:
```
https://aidoku-community.github.io/sources/index.min.json
```

Users can add additional repositories in the Extensions tab.

## Supported Sources

### Native Implementations (Always work)
- **MangaDex** (`multi.mangadex`) - Full API implementation
- **AsuraScans** (`en.asurascans`) - HTML scraping implementation

### WASM Sources (Requires WasmInterpreter package)
All other sources from Aidoku repositories will work once WasmInterpreter is added.

## File Structure

```
ManhwaLook/
├── API/
│   ├── AidokuWasmRuntime.swift   (WASM execution engine)
│   ├── WasmSourceRuntime.swift   (Source router + native implementations)
│   └── SuwayomiAPI.swift         (legacy, can be removed)
├── Models/
│   ├── AidokuSource.swift        (Source/manga/chapter/page models)
│   └── ... (existing models)
├── Stores/
│   ├── SourceManager.swift       (Extension management)
│   └── ... (existing stores)
├── Views/
│   ├── BrowseView.swift          (Source browsing)
│   ├── ExtensionsView.swift      (Extension management)
│   └── ... (existing views)
└── Root Files/
    ├── ContentView.swift
    └── ManhwaLookApp.swift
```

## WASM Host Functions Reference

The following host functions are provided to WASM sources:

### std (Standard Library)
- `create_string(ptr, len)` - Create string from memory
- `read_string(descriptor, ptr)` - Write string to memory
- `read_string_len(descriptor)` - Get string length
- `create_array()` - Create empty array
- `array_len(descriptor)` - Get array length
- `array_get(descriptor, index)` - Get array element
- `array_append(array, value)` - Append to array
- `create_object()` - Create empty object
- `object_set(obj, key, value)` - Set object property
- `object_get(obj, key)` - Get object property
- `destroy(descriptor)` - Free descriptor
- `print(descriptor)` - Debug print

### net (Network)
- `request_init(method)` - Initialize HTTP request
- `request_set_url(req, url)` - Set request URL
- `request_set_header(req, key, value)` - Set request header
- `request_set_body(req, body)` - Set request body
- `request_send(req)` - Send request (blocking)
- `get_data(req, ptr)` - Get response data
- `get_data_size(req)` - Get response data size
- `json(req)` - Parse response as JSON
- `html(req)` - Parse response as HTML

### json (JSON Parsing)
- `parse(string)` - Parse JSON string
- `typeof(descriptor)` - Get value type
- `as_string/int/float/bool(descriptor)` - Type conversion
- `array_get(arr, index)` - Get array element
- `array_len(arr)` - Get array length
- `object_get(obj, key)` - Get object property
- `object_keys/values(obj)` - Get object keys/values

### html (HTML Parsing)
- `parse(string)` - Parse HTML string
- `select(node, selector)` - CSS selector query
- `attr(node, name)` - Get attribute value
- `text(node)` - Get text content
- `html/outer_html(node)` - Get inner/outer HTML
- `first/last(array)` - Get first/last element
- `array_len/get(array, index)` - Array operations

### defaults (Storage)
- `get(key)` - Get stored value
- `set(key, value)` - Store value

## Troubleshooting

### "WASM runtime not available"
Add the WasmInterpreter package to your Xcode project.

### "Source not installed"
Install the source from the Extensions tab first.

### Source not loading content
1. Check if it's a native source (MangaDex, AsuraScans work without WASM)
2. Ensure WasmInterpreter is properly added
3. Check console for WASM execution errors

## TODO

- [x] Basic WASM runtime implementation
- [x] Native MangaDex implementation
- [x] Native AsuraScans implementation
- [x] Extension installation/uninstallation
- [ ] WebView-based Cloudflare bypass for protected sites
- [ ] Source settings/preferences UI
- [ ] Filter support for search
- [ ] Migration from Suwayomi library
- [ ] Backup/restore for installed sources
