// SPDX-FileCopyrightText: None
// SPDX-FileContributor: Claude (AI-generated)
//
// SPDX-License-Identifier: CC0-1.0

// Compiles a .metal shader to a .air file, as `xcrun metal -c` does, but with the copy of
// the compiler that macOS has built in, so Xcode isn't needed.
//
// Usage: xcrun-metal -c <input> -o <output>

#import <Metal/Metal.h>

// Apple's headers only list this method for another class, but Metal libraries have it too.
// Declaring it here lets the compiler accept the call.
@interface NSObject (MTLLibrarySPI)
- (BOOL)serializeToURL:(NSURL *)url error:(NSError **)error;
@end

static void fail(NSString *message) {
  fprintf(stderr, "xcrun-metal: %s\n", message.UTF8String);
  exit(1);
}

int main(int argc, char **argv) {
  @autoreleasepool {
    // Find -c and -o, and skip everything else that `xcrun metal` would accept
    NSString *input = nil, *output = nil;
    for (int i = 1; i + 1 < argc; i++) {
      if (!strcmp(argv[i], "-o")) output = @(argv[++i]);
      else if (!strcmp(argv[i], "-c")) input = @(argv[++i]);
    }
    if (!input || !output) fail(@"expected -c <input> -o <output>");

    // Read the shader's source code. Most Apple functions report failure by returning nil
    // (null) and filling in `error`
    NSError *error = nil;
    NSString *source = [NSString stringWithContentsOfFile:input encoding:NSUTF8StringEncoding error:&error];
    if (!source) fail(error.description);

    // The GPU, which is the way into the built-in compiler
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) fail(@"no Metal device; is the Nix sandbox on?");

    // Compile it. An ordinary library drops functions that no shader in the file calls, and
    // a dynamic one keeps them, as a .so keeps its exported functions
    MTLCompileOptions *options = [MTLCompileOptions new];
    options.languageVersion = MTLLanguageVersion3_1;
    options.libraryType = MTLLibraryTypeDynamic;
    options.installName = input.lastPathComponent;
    options.allowReferencingUndefinedSymbols = YES; // the dxmt.air.* functions
    id library = [device newLibraryWithSource:source options:options error:&error];
    if (!library) fail(error.description);

    // The compiler can only save a .metallib, which is an archive, like a .a file in C
    NSString *metallib = [output stringByAppendingString:@".metallib"];
    if (![library serializeToURL:[NSURL fileURLWithPath:metallib] error:&error]) fail(error.description);
    NSData *data = [NSData dataWithContentsOfFile:metallib];
    [NSFileManager.defaultManager removeItemAtPath:metallib error:nil];

    // Find the .air data inside the archive. It starts with 4 known bytes, followed by its
    // version, offset, size and CPU type
    NSData *magic = [NSData dataWithBytes:"\xde\xc0\x17\x0b" length:4];
    NSRange found = [data rangeOfData:magic options:0 range:NSMakeRange(0, data.length)];
    if (found.location == NSNotFound || found.location + 20 > data.length) fail(@"no bitcode in the library");
    uint32_t header[5];
    [data getBytes:header range:NSMakeRange(found.location, sizeof(header))];
    NSUInteger size = (NSUInteger)header[2] + header[3];
    if (found.location + size > data.length) fail(@"truncated bitcode");
    // Copy it out, padded with zeros to a multiple of 16 bytes, as Xcode's compiler does
    NSMutableData *air = [[data subdataWithRange:NSMakeRange(found.location, size)] mutableCopy];
    air.length = (size + 15) / 16 * 16;
    if (![air writeToFile:output options:0 error:&error]) fail(error.description);
  }
  return 0;
}
