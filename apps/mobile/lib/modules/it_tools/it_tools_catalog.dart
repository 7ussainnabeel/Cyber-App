class ItToolDef {
  final String id;
  final String name;
  final String category;
  final String description;
  final String placeholder;

  const ItToolDef({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.placeholder = 'Enter input...',
  });
}

/// Complete 85-tool catalog mirrored from repositories/upstream/it-tools/src/tools/
const List<ItToolDef> kUpstreamItTools = [
  // Crypto & Security
  ItToolDef(id: 'token-generator', name: 'Token Generator', category: 'Crypto', description: 'Generate random string with customizable chars'),
  ItToolDef(id: 'hash-text', name: 'Hash Text', category: 'Crypto', description: 'Hash text using MD5, SHA1, SHA256, SHA512'),
  ItToolDef(id: 'bcrypt', name: 'Bcrypt Hash / Verify', category: 'Crypto', description: 'Hash and compare text strings using bcrypt-style salt'),
  ItToolDef(id: 'uuid-generator', name: 'UUIDs Generator', category: 'Crypto', description: 'Generate Universally Unique Identifiers (v4)'),
  ItToolDef(id: 'ulid-generator', name: 'ULID Generator', category: 'Crypto', description: 'Generate Universally Unique Lexicographically Sortable IDs'),
  ItToolDef(id: 'encryption', name: 'Encrypt / Decrypt Text', category: 'Crypto', description: 'Symmetric XOR/stream cipher & Base64 envelope'),
  ItToolDef(id: 'bip39-generator', name: 'BIP39 Passphrase Generator', category: 'Crypto', description: 'Generate mnemonic passphrase words'),
  ItToolDef(id: 'hmac-generator', name: 'HMAC Generator', category: 'Crypto', description: 'Compute HMAC-SHA256 (format: key|message)', placeholder: 'secretKey|message'),
  ItToolDef(id: 'rsa-key-pair-generator', name: 'RSA Key Pair Generator', category: 'Crypto', description: 'Generate keypair parameters / fingerprint'),
  ItToolDef(id: 'password-strength-analyser', name: 'Password Strength Analyser', category: 'Crypto', description: 'Estimate password entropy and crack time'),
  ItToolDef(id: 'pdf-signature-checker', name: 'PDF Signature Checker', category: 'Crypto', description: 'Inspect PDF signature metadata markers'),
  ItToolDef(id: 'otp-code-generator-and-validator', name: 'OTP Code Generator', category: 'Crypto', description: 'Generate RFC 6238 TOTP from Base32 secret', placeholder: 'JBSWY3DPEHPK3PXP'),

  // Converters
  ItToolDef(id: 'date-time-converter', name: 'Date-Time Converter', category: 'Converters', description: 'Convert ISO, Unix epoch, UTC & local timestamps'),
  ItToolDef(id: 'integer-base-converter', name: 'Integer Base Converter', category: 'Converters', description: 'Convert number between bin, oct, dec, hex', placeholder: '255'),
  ItToolDef(id: 'roman-numeral-converter', name: 'Roman Numeral Converter', category: 'Converters', description: 'Convert between Arabic and Roman numerals', placeholder: '2026'),
  ItToolDef(id: 'base64-string-converter', name: 'Base64 String Encode / Decode', category: 'Converters', description: 'Encode or decode Base64 strings (prefix dec: to decode)'),
  ItToolDef(id: 'base64-file-converter', name: 'Base64 File Converter', category: 'Converters', description: 'Convert raw text/hex bytes to Base64 data URI'),
  ItToolDef(id: 'color-converter', name: 'Color Converter', category: 'Converters', description: 'Convert HEX (#00E5C3) to RGB & HSL', placeholder: '#00E5C3'),
  ItToolDef(id: 'case-converter', name: 'Case Converter', category: 'Converters', description: 'Convert text to camelCase, snake_case, kebab-case, UPPER'),
  ItToolDef(id: 'text-to-nato-alphabet', name: 'Text to NATO Alphabet', category: 'Converters', description: 'Transform text into NATO phonetic alphabet'),
  ItToolDef(id: 'text-to-binary', name: 'Text to ASCII Binary', category: 'Converters', description: 'Convert text to 8-bit binary representation'),
  ItToolDef(id: 'text-to-unicode', name: 'Text to Unicode', category: 'Converters', description: 'Convert text to \\uXXXX Unicode codepoints'),
  ItToolDef(id: 'yaml-to-json-converter', name: 'YAML to JSON', category: 'Converters', description: 'Convert simple key: value YAML to JSON'),
  ItToolDef(id: 'yaml-to-toml', name: 'YAML to TOML', category: 'Converters', description: 'Convert simple YAML to TOML'),
  ItToolDef(id: 'json-to-yaml-converter', name: 'JSON to YAML', category: 'Converters', description: 'Convert JSON object to YAML'),
  ItToolDef(id: 'json-to-toml', name: 'JSON to TOML', category: 'Converters', description: 'Convert JSON object to TOML'),
  ItToolDef(id: 'list-converter', name: 'List Converter', category: 'Converters', description: 'Sort, deduplicate, and transform newline lists'),
  ItToolDef(id: 'toml-to-json', name: 'TOML to JSON', category: 'Converters', description: 'Convert TOML key=value pairs to JSON'),
  ItToolDef(id: 'toml-to-yaml', name: 'TOML to YAML', category: 'Converters', description: 'Convert TOML key=value pairs to YAML'),
  ItToolDef(id: 'xml-to-json', name: 'XML to JSON', category: 'Converters', description: 'Extract XML tags into JSON structure'),
  ItToolDef(id: 'json-to-xml', name: 'JSON to XML', category: 'Converters', description: 'Convert JSON object into XML tags'),
  ItToolDef(id: 'markdown-to-html', name: 'Markdown to HTML', category: 'Converters', description: 'Convert Markdown headings, bold, code & links to HTML'),

  // Web & Data
  ItToolDef(id: 'url-encoder', name: 'Encode / Decode URL', category: 'Web', description: 'URL-encode text (prefix dec: to decode)'),
  ItToolDef(id: 'html-entities', name: 'Escape HTML Entities', category: 'Web', description: 'Escape <, >, &, quotes for safe HTML'),
  ItToolDef(id: 'url-parser', name: 'URL Parser', category: 'Web', description: 'Parse scheme, host, port, path, and query params', placeholder: 'https://example.com:8443/api?v=1'),
  ItToolDef(id: 'device-information', name: 'Device Information', category: 'Web', description: 'Inspect local OS, Dart runtime & CPU core count'),
  ItToolDef(id: 'basic-auth-generator', name: 'Basic Auth Generator', category: 'Web', description: 'Generate HTTP Basic Auth header (user:pass)', placeholder: 'admin:secret'),
  ItToolDef(id: 'meta-tag-generator', name: 'Open Graph Meta Generator', category: 'Web', description: 'Generate HTML <meta> tags from title|description'),
  ItToolDef(id: 'mime-types', name: 'MIME Types Lookup', category: 'Web', description: 'Lookup extension <-> MIME type (e.g. json, pdf, png)', placeholder: 'json'),
  ItToolDef(id: 'jwt-parser', name: 'JWT Parser', category: 'Web', description: 'Decode JWT header & payload claims'),
  ItToolDef(id: 'slugify-string', name: 'Slugify String', category: 'Web', description: 'Make a string URL-safe'),
  ItToolDef(id: 'html-wysiwyg-editor', name: 'HTML Preview / Stripper', category: 'Web', description: 'Strip or inspect HTML tags'),
  ItToolDef(id: 'user-agent-parser', name: 'User-Agent Parser', category: 'Web', description: 'Identify browser, OS, and engine from User-Agent'),
  ItToolDef(id: 'http-status-codes', name: 'HTTP Status Codes', category: 'Web', description: 'Lookup HTTP status code meaning (e.g. 403, 429)', placeholder: '403'),
  ItToolDef(id: 'json-diff', name: 'JSON Diff', category: 'Web', description: 'Compare two JSON payloads separated by ---'),
  ItToolDef(id: 'safelink-decoder', name: 'Outlook Safelink Decoder', category: 'Web', description: 'Extract target url= parameter from Safelink URLs'),

  // Images & Media
  ItToolDef(id: 'qr-code-generator', name: 'QR Code Matrix Generator', category: 'Images & Media', description: 'Generate ASCII QR / URI payload summary'),
  ItToolDef(id: 'wifi-qr-code-generator', name: 'WiFi QR Payload Generator', category: 'Images & Media', description: 'Build WIFI:T:WPA;S:ssid;P:pass;; (format: ssid|pass)', placeholder: 'MyWiFi|MySecretPass'),
  ItToolDef(id: 'svg-placeholder-generator', name: 'SVG Placeholder Generator', category: 'Images & Media', description: 'Generate SVG placeholder markup (format: WxH)', placeholder: '400x200'),
  ItToolDef(id: 'camera-recorder', name: 'Media Capture Info', category: 'Images & Media', description: 'Native device camera/media capability reference'),

  // Development
  ItToolDef(id: 'git-memo', name: 'Git Cheatsheet', category: 'Development', description: 'Essential Git commands & workflows'),
  ItToolDef(id: 'random-port-generator', name: 'Random Port Generator', category: 'Development', description: 'Generate random non-privileged TCP/UDP port (1024-65535)'),
  ItToolDef(id: 'crontab-generator', name: 'Crontab Expression Helper', category: 'Development', description: 'Explain or generate cron schedules', placeholder: '*/5 * * * *'),
  ItToolDef(id: 'json-viewer', name: 'JSON Prettify & Format', category: 'Development', description: 'Validate and pretty-print JSON'),
  ItToolDef(id: 'json-minify', name: 'JSON Minify', category: 'Development', description: 'Remove whitespace from JSON'),
  ItToolDef(id: 'json-to-csv', name: 'JSON to CSV', category: 'Development', description: 'Convert JSON array of objects to CSV'),
  ItToolDef(id: 'sql-prettify', name: 'SQL Prettify', category: 'Development', description: 'Format SQL queries with clause line breaks'),
  ItToolDef(id: 'chmod-calculator', name: 'Chmod Calculator', category: 'Development', description: 'Convert octal chmod (e.g. 755) to rwx permissions', placeholder: '755'),
  ItToolDef(id: 'docker-run-to-docker-compose-converter', name: 'Docker Run to Compose', category: 'Development', description: 'Convert docker run command into compose YAML', placeholder: 'docker run -d -p 8080:80 --name web nginx'),
  ItToolDef(id: 'xml-formatter', name: 'XML Formatter', category: 'Development', description: 'Indent and format XML documents'),
  ItToolDef(id: 'yaml-viewer', name: 'YAML Prettify & Validate', category: 'Development', description: 'Inspect and normalize YAML indentation'),
  ItToolDef(id: 'email-normalizer', name: 'Email Normalizer', category: 'Development', description: 'Normalize Gmail/plus-addressing & lowercase domains'),
  ItToolDef(id: 'regex-tester', name: 'Regex Tester', category: 'Development', description: 'Test regex against text (format: pattern\\n---\\ntext)', placeholder: '\\d+\\n---\\nPort 443 and 8080'),
  ItToolDef(id: 'regex-memo', name: 'Regex Cheatsheet', category: 'Development', description: 'Regular expression syntax reference'),

  // Network
  ItToolDef(id: 'ipv4-subnet-calculator', name: 'IPv4 Subnet Calculator', category: 'Network', description: 'Calculate network, netmask, broadcast & usable hosts', placeholder: '10.0.0.0/24'),
  ItToolDef(id: 'ipv4-address-converter', name: 'IPv4 Address Converter', category: 'Network', description: 'Convert IPv4 to decimal, hex, and binary', placeholder: '192.168.1.10'),
  ItToolDef(id: 'ipv4-range-expander', name: 'IPv4 Range Expander', category: 'Network', description: 'Calculate host count between start-end IPs', placeholder: '192.168.1.10-192.168.1.50'),
  ItToolDef(id: 'mac-address-lookup', name: 'MAC Address Vendor Lookup', category: 'Network', description: 'Identify OUI prefix & locally-administered bit', placeholder: '00:1A:2B:3C:4D:5E'),
  ItToolDef(id: 'mac-address-generator', name: 'MAC Address Generator', category: 'Network', description: 'Generate random unicast MAC address'),
  ItToolDef(id: 'ipv6-ula-generator', name: 'IPv6 ULA Generator', category: 'Network', description: 'Generate RFC 4193 fd00::/48 Unique Local Address'),

  // Math & Measurement
  ItToolDef(id: 'math-evaluator', name: 'Math Evaluator', category: 'Math', description: 'Evaluate arithmetic expressions (+, -, *, /)', placeholder: '(128 * 4) + 64'),
  ItToolDef(id: 'eta-calculator', name: 'ETA Calculator', category: 'Math', description: 'Estimate remaining time (total|done|seconds)', placeholder: '1000|250|60'),
  ItToolDef(id: 'percentage-calculator', name: 'Percentage Calculator', category: 'Math', description: 'Calculate X% of Y (format: percent|total)', placeholder: '15|240'),
  ItToolDef(id: 'chronometer', name: 'Chronometer / Timestamp', category: 'Measurement', description: 'Current high-resolution epoch & ISO timestamp'),
  ItToolDef(id: 'temperature-converter', name: 'Temperature Converter', category: 'Measurement', description: 'Convert Celsius to Fahrenheit and Kelvin', placeholder: '25'),
  ItToolDef(id: 'benchmark-builder', name: 'Benchmark Builder', category: 'Measurement', description: 'Compute mean, min, max & p95 from comma numbers', placeholder: '12,15,14,19,11,42'),

  // Text & Data
  ItToolDef(id: 'lorem-ipsum-generator', name: 'Lorem Ipsum Generator', category: 'Text', description: 'Generate placeholder paragraphs'),
  ItToolDef(id: 'text-statistics', name: 'Text Statistics', category: 'Text', description: 'Count characters, words, lines, and bytes'),
  ItToolDef(id: 'emoji-picker', name: 'Emoji Reference', category: 'Text', description: 'Common security & ops emojis'),
  ItToolDef(id: 'string-obfuscator', name: 'String Obfuscator', category: 'Text', description: 'Mask secrets/tokens keeping first & last chars'),
  ItToolDef(id: 'text-diff', name: 'Text Diff', category: 'Text', description: 'Compare two text blocks separated by ---'),
  ItToolDef(id: 'numeronym-generator', name: 'Numeronym Generator', category: 'Text', description: 'Convert words like kubernetes -> k8s', placeholder: 'kubernetes'),
  ItToolDef(id: 'ascii-text-drawer', name: 'ASCII Text Banner', category: 'Text', description: 'Render framed ASCII banner for text'),
  ItToolDef(id: 'keycode-info', name: 'Keycode / ASCII Info', category: 'Development', description: 'Inspect decimal & hex ASCII codes for characters'),
  ItToolDef(id: 'iban-validator-and-parser', name: 'IBAN Validator & Parser', category: 'Data', description: 'Validate IBAN mod-97 checksum & country code', placeholder: 'DE89370400440532013000'),
  ItToolDef(id: 'phone-parser-and-formatter', name: 'Phone Parser & Formatter', category: 'Data', description: 'Normalize E.164 phone digits', placeholder: '+1 (415) 555-0199'),
];
