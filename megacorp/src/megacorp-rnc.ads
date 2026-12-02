--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

with Interfaces;

--  RNC ProPack method 1. The header and the block shape are the
--  public description: "RNC", a method byte, big-endian sizes,
--  two CRC-16 words, and the overlap size. A file with no "RNC"
--  signature is already unpacked and is copied through.
package Megacorp.RNC is
   type Byte is new Interfaces.Unsigned_8;
   type Bytes is array (Natural range <>) of Byte;

   type Status is
     (Done, Raw, Bad_Method, Bad_Header,
      Bad_Crc, Bad_Size, Truncated, Overrun);

   --  Unpack Count bytes of Source into Dest. Done is a method-1
   --  stream whose CRC and length match. Raw is a file that does
   --  not start with the signature.
   function Unpack
     (Source : Bytes;
      Count : Natural;
      Dest : out Bytes;
      Used : out Natural) return Status
     with Pre => Count <= Source'Length,
          Post =>
            (if Unpack'Result in Done | Raw then Used <= Dest'Length);

   --  Test encoder. It writes a valid method-1 stream of literals,
   --  or, when the second half repeats the first, one copy pair.
   --  It is not a general compressor.
   function Pack
     (Source : Bytes;
      Dest : out Bytes;
      Used : out Natural) return Status
     with Pre => Source'Length <= 65_536,
          Post =>
            (if Pack'Result = Done then Used <= Dest'Length);
end Megacorp.RNC;
