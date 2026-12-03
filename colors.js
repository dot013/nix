/**
 * @author trbrc
 * @license ISC
 * @link https://www.npmjs.com/package/oklab
 */
const oklab = {
  /*
    The functions in this object, "oklab", are copied from the package "oklab"
    <https://www.npmjs.com/package/oklab> in the NPM registry, licensed under
    the ISC license as noted in it's package.json file <https://www.npmjs.com/package/oklab?activeTab=code>.
    A copy of said license is available at https://opensource.org/license/isc and
    below:
    Copyright <YEAR> <OWNER>

    Permission to use, copy, modify, and/or distribute this software for any
    purpose with or without fee is hereby granted, provided that the above
    copyright notice and this permission notice ap* pear in all copies.

    THE SOFTWARE IS PROVIDED “AS IS” AND THE AUTHOR DISCLAIMS ALL WARRANTIES
    WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
    MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
    ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
    WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
    ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
    OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
   */

  oklabToLinearSRGB({ L, a, b }) {
    const l = (L + a * +0.3963377774 + b * +0.2158037573) ** 3;
    const m = (L + a * -0.1055613458 + b * -0.0638541728) ** 3;
    const s = (L + a * -0.0894841775 + b * -1.291485548) ** 3;

    return {
      r: l * +4.0767245293 + m * -3.3072168827 + s * +0.2307590544,
      g: l * -1.2681437731 + m * +2.6093323231 + s * -0.341134429,
      b: l * -0.0041119885 + m * -0.7034763098 + s * +1.7068625689,
    };
  },
  linearSRGBToOklab({ r, g, b }) {
    const l = Math.cbrt(
      r * +0.412165612 + g * +0.536275208 + b * +0.0514575653,
    );
    const m = Math.cbrt(
      r * +0.211859107 + g * +0.6807189584 + b * +0.107406579,
    );
    const s = Math.cbrt(
      r * +0.0883097947 + g * +0.2818474174 + b * +0.6302613616,
    );

    return {
      L: l * +0.2104542553 + m * +0.793617785 + s * -0.0040720468,
      a: l * +1.9779984951 + m * -2.428592205 + s * +0.4505937099,
      b: l * +0.0259040371 + m * +0.7827717662 + s * -0.808675766,
    };
  },
  linearSRGBToOklabLightness({ r, g, b }) {
    const l = Math.cbrt(
      r * +0.412165612 + g * +0.536275208 + b * +0.0514575653,
    );
    const m = Math.cbrt(
      r * +0.211859107 + g * +0.6807189584 + b * +0.107406579,
    );
    const s = Math.cbrt(
      r * +0.0883097947 + g * +0.2818474174 + b * +0.6302613616,
    );

    return l * +0.2104542553 + m * +0.793617785 + s * -0.0040720468;
  },
  mixOklab({ L: L0, a: a0, b: b0 }, { L: L1, a: a1, b: b1 }, mix = 0.5) {
    return {
      L: L0 * (1 - mix) + L1 * mix,
      a: a0 * (1 - mix) + a1 * mix,
      b: b0 * (1 - mix) + b1 * mix,
    };
  },
};

const hex = {
  toRGB(hex) {
    // Remove '#' if present
    hex = hex.replace(/^#/, "");

    // Parse 6-digit hex
    const r = parseInt(hex.substring(0, 2), 16);
    const g = parseInt(hex.substring(2, 4), 16);
    const b = parseInt(hex.substring(4, 6), 16);

    return { r, g, b };
  },
  fromRGB({ r, g, b }) {
    r = Math.round(r).toString(16);
    g = Math.round(g).toString(16);
    b = Math.round(b).toString(16);

    if (r.length == 1) {
      r = "0" + r;
    }
    if (g.length == 1) {
      g = "0" + g;
    }
    if (b.length == 1) {
      b = "0" + b;
    }

    return "#" + r + g + b;
  },
};

const palette = {};

palette.base00 = oklab.linearSRGBToOklab(hex.toRGB("#000001")); // Default Background
palette.base05 = oklab.linearSRGBToOklab(hex.toRGB("#f2f2f2")); // Default Foreground

palette.base01 = oklab.mixOklab(palette.base00, palette.base05, 0.3); // Lighter Background
palette.base02 = oklab.mixOklab(palette.base00, palette.base05, 0.4); // Selection Backgrond
palette.base03 = oklab.mixOklab(palette.base00, palette.base05, 0.5); // Comments, Innvisibles, Line Highlight
palette.base04 = oklab.mixOklab(palette.base00, palette.base05, 0.6); // Dark Foreground

palette.base06 = oklab.mixOklab(palette.base00, palette.base05, 0.8); // Light Foreground
palette.base07 = oklab.mixOklab(palette.base00, palette.base05, 0.9); // Light Background

for (const [k, v] of Object.entries(palette)) {
  palette[k] = hex.fromRGB(oklab.oklabToLinearSRGB(v));
}

palette.base08 = "#f38ba8"; // red
palette.base09 = "#fab387"; // peach
palette.base0A = "#f9e2af"; // yellow
palette.base0B = "#a6e3a1"; // green
palette.base0C = "#94e2d5"; // teal
palette.base0D = "#89b4fa"; // blue
palette.base0E = "#cba6f7"; // mauve
palette.base0F = "#f2cdcd"; // flamingo

const colors = {
  system: "base16",
  name: "Frappuccino (based on Catppuccin Mocha)",
  author: "https://github.com/catppuccin/catppuccin",
  variant: "dark",
  palette: palette,
};

console.log(JSON.stringify(colors, null, 2));
