function digest = sha256(bytes, opts)
%sha256 SHA-256 digest of bytes in memory, with no Java.
%
%   DIGEST = prodserver.mcp.crypto.sha256(BYTES) returns the 32-byte digest
%   (1-by-32 uint8) of the uint8 vector BYTES (FIPS 180-4). On Windows it
%   uses .NET's System.Security.Cryptography.SHA256 (about 560 MB/s);
%   elsewhere the implementation in plain MATLAB (about 1 MB/s), in which
%   MATLAB integer arithmetic saturates, so every 32-bit addition is done in
%   double and reduced mod 2^32 and rotations use bitshift and bitor on
%   uint32. Its user is frameworkIdentity, which hashes the framework's
%   files for a development copy's identity (dev-<hash>): there, on Linux
%   and macOS, about a second per megabyte of the framework.
%
%   sha256(BYTES, method="matlab") runs the plain-MATLAB implementation on
%   any platform, so its tests run everywhere; method="auto" is the default.

% Copyright 2026 The MathWorks, Inc.

    arguments
        bytes (1,:) uint8
        opts.method (1,1) string {mustBeMember(opts.method, ["auto", "matlab"])} = "auto"
    end

    if ispc && opts.method == "auto"
        % mscorlib must be loaded before System.Security.Cryptography
        % resolves on an MPS worker in multi-MCOS mode.
        NET.addAssembly("mscorlib");
        digest = uint8(System.Security.Cryptography.SHA256.Create().ComputeHash(bytes));
        digest = reshape(digest, 1, []);
        return
    end

    K = uint32([ ...
        0x428a2f98 0x71374491 0xb5c0fbcf 0xe9b5dba5 0x3956c25b 0x59f111f1 0x923f82a4 0xab1c5ed5 ...
        0xd807aa98 0x12835b01 0x243185be 0x550c7dc3 0x72be5d74 0x80deb1fe 0x9bdc06a7 0xc19bf174 ...
        0xe49b69c1 0xefbe4786 0x0fc19dc6 0x240ca1cc 0x2de92c6f 0x4a7484aa 0x5cb0a9dc 0x76f988da ...
        0x983e5152 0xa831c66d 0xb00327c8 0xbf597fc7 0xc6e00bf3 0xd5a79147 0x06ca6351 0x14292967 ...
        0x27b70a85 0x2e1b2138 0x4d2c6dfc 0x53380d13 0x650a7354 0x766a0abb 0x81c2c92e 0x92722c85 ...
        0xa2bfe8a1 0xa81a664b 0xc24b8b70 0xc76c51a3 0xd192e819 0xd6990624 0xf40e3585 0x106aa070 ...
        0x19a4c116 0x1e376c08 0x2748774c 0x34b0bcb5 0x391c0cb3 0x4ed8aa4a 0x5b9cca4f 0x682e6ff3 ...
        0x748f82ee 0x78a5636f 0x84c87814 0x8cc70208 0x90befffa 0xa4506ceb 0xbef9a3f7 0xc67178f2]);
    H = uint32([0x6a09e667 0xbb67ae85 0x3c6ef372 0xa54ff53a ...
                0x510e527f 0x9b05688c 0x1f83d9ab 0x5be0cd19]);

    % Padding: 0x80, zeros, then the bit length as a 64-bit big-endian number.
    nbits = numel(bytes) * 8;
    padded = [bytes, uint8(128), zeros(1, mod(55 - numel(bytes), 64), "uint8")];
    lenBytes = zeros(1, 8, "uint8");
    for k = 8:-1:1
        lenBytes(k) = uint8(mod(nbits, 256));
        nbits = floor(nbits / 256);
    end
    padded = [padded, lenBytes];

    for block = 1:64:numel(padded)
        chunk = double(padded(block:block+63));
        W = zeros(1, 64, "uint32");
        for t = 1:16
            j = 4*(t-1) + 1;
            W(t) = uint32(chunk(j)*2^24 + chunk(j+1)*2^16 + chunk(j+2)*2^8 + chunk(j+3));
        end
        for t = 17:64
            s0 = bitxor(bitxor(rotr(W(t-15), 7), rotr(W(t-15), 18)), bitshift(W(t-15), -3));
            s1 = bitxor(bitxor(rotr(W(t-2), 17), rotr(W(t-2), 19)), bitshift(W(t-2), -10));
            W(t) = add32(W(t-16), s0, W(t-7), s1);
        end
        a = H(1); b = H(2); c = H(3); d = H(4);
        e = H(5); f = H(6); g = H(7); h = H(8);
        for t = 1:64
            S1 = bitxor(bitxor(rotr(e, 6), rotr(e, 11)), rotr(e, 25));
            ch = bitxor(bitand(e, f), bitand(bitcmp(e), g));
            temp1 = add32(h, S1, ch, K(t), W(t));
            S0 = bitxor(bitxor(rotr(a, 2), rotr(a, 13)), rotr(a, 22));
            maj = bitxor(bitxor(bitand(a, b), bitand(a, c)), bitand(b, c));
            temp2 = add32(S0, maj);
            h = g; g = f; f = e;
            e = add32(d, temp1);
            d = c; c = b; b = a;
            a = add32(temp1, temp2);
        end
        H = [add32(H(1), a), add32(H(2), b), add32(H(3), c), add32(H(4), d), ...
             add32(H(5), e), add32(H(6), f), add32(H(7), g), add32(H(8), h)];
    end

    digest = zeros(1, 32, "uint8");
    for k = 1:8
        w = double(H(k));
        digest(4*k-3:4*k) = uint8([floor(w/2^24), mod(floor(w/2^16), 256), ...
            mod(floor(w/2^8), 256), mod(w, 256)]);
    end
end

function r = rotr(x, n)
    r = bitor(bitshift(x, -n), bitshift(x, 32 - n));
end

function s = add32(varargin)
    total = 0;
    for k = 1:nargin
        total = total + double(varargin{k});
    end
    s = uint32(mod(total, 2^32));
end
