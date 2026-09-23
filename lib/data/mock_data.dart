import '../models/types.dart';

const List<Category> categories = [
  Category(
    id: 'seafood',
    name: 'Seafood',
    itemCount: '48 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuC1014_TrZAXv1o3qfuVn81hHWyKtjZDVpdUOYXJDLDkgCojVbGQOV9NdEpjNENjS8VWyTjVZz2mnqmyc5WBR6WeZlujKn0T1W6u8jcVZs2Sey2F3Zpq5lWQN27u_g8Sy2yuBSgS2RzYP5Gpo_XpAs5yhDeZDA4ufl9NKnKFeXnr-Gof-2EMbruyrhPx_badCqDANeBAa14Gwjt8LbP8IXwe6df4e8gfTjGjR9L4BtQ-_fLzgoHbcnrZ84bkWLekBDQvO8nbOYMbQ',
  ),
  Category(
    id: 'meat',
    name: 'Meat',
    itemCount: '32 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAWB_e5yMDigOGvOgemJLNWOpsnMA6U5QumALcfGfEx-9StlYKs_5Z-YUAedXSYqEVO_hrBvewfGeZ5tnxtm3a3pU4alzOXLJEpwFzmuTtvb_e9hEY8lmnEkgsEznc2bETQDLoqvyzhaio_FYiE5zClqu7WRC97hafp-OgxpgZ_ih28dtBa8BSY6yFmM_TxEEBVQvUmITf7zJqtcBV2J184ZaSkcMsMcBbHX46WgDsHJmGdCiYzfXKxEbIuXcNjdrjJDWXnEnHbzQ',
  ),
  Category(
    id: 'vegetables',
    name: 'Vegetables',
    itemCount: '120 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuC0u4RzbPeKqVkd3uZUkOMQzd79RtQNO_RYqpNEpHx1Vq4n9vlzSC972PJu4FBNaVX3NQvsRv0Gw22LVwFSD0rHaiasUSZ3OKGYY8_AwVL6q0Pf_ZufcJ3ccy06jmWHhRMtsUZPZ_-6YD-Z-Ds2MeL8qxpYGLHRWqLeO6995jiytFUouB5GfZxsLwjyIWIVpyA4WlHnjmEQQnFtNgnBedA4w5o82-EFe6s1tQJGX_eIu5lDcQZzpsrEbxW-hGDCcySZoLbsElcxIg',
  ),
  Category(
    id: 'fruits',
    name: 'Fruits',
    itemCount: '65 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAtTWSM8j0KvHDOJqPR0EcHR5km37hq8Ckiz61rUFCP57t9vi9Ovdrlp2Ed85wbjh8cs-SLiCowMB3TDmbMRZjHCXmr9j3K_hoSLhbdVIfKoQ0g2Fz7Yw-p-Ha9dqkbHE237rgrPjZmRTMi0GF8VxWCUjiFCCuXjYtJya0-phnkuWRPtzpSEUmdVdZP5LEumTbNl4syAbxpndNNbaQadab-ZoouxfdjdPxjhxth8QhpXjdJtgUO265BjffmO_TfBhVPpNVOBN-Vew',
  ),
  Category(
    id: 'dairy',
    name: 'Dairy',
    itemCount: '24 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuBIySlfIykYe-ZVZGW-J_LMWeoBeEZR8hOv57rDbCrDybiBWXaa6DpQLWIXJfBU7fCB--zG7bgGuvdE8a538153sb6wZTrBkIhwbhlq9nvBBPEKdkhSxQGmvIZ8SKl-n-PK9lg4xdxAK4cPUGgRNzeuKkuedIVcfPNuFOgcBVEX73652-9PwexaCbaVOWGatsokhycgOWdm2R466Vh1ybKy8Ra2LYBqN7L73UfLi0_HVGiwuReFO1YfPcrL1Hppnvq-ULRLTtk2jg',
  ),
  Category(
    id: 'staples',
    name: 'Staples',
    itemCount: '80 Items',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuCZXE22vmRfFMC6iCTCKWL7xs0HuYsCkuZihwslUsFeDoAX9_lvvADD7mExwmqa4YFkBcXib5cDANRSQgpuDZt6FqNr1SPCCbk9A3nnGvsQfiy1lJk1uCqxYhGnDYeaySVuLLeC1QeWqJ5zOufqBXJA_utBhGFUfwD1FhcH8fR6T9L9mU3245Y2prYi00_V_s0nV19PR5vWXL6wXDLU_4ZuJDRcTRlO5PuLCcxvpRSNfWxVw6A48RfgMIyqs-PPW-KBP2x2a0kFLg',
  ),
];

const List<Product> products = [
  Product(
    id: 'p1',
    name: 'King Fish (Surmai)',
    subName: 'Vanjaram Steaks',
    price: 650.0,
    weight: '500g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAF1hJy-091DEQBRGqwQH2HrO4Ts64i_UxGlAdabFqi8tWzsEbzFwDt1IeCtk9IJXOz3S2Ia2laHe3noxVEop3SkngJjlH0ZCeQRNzM2swKDoWEsQmGMY1Azgh_6joZVdi205lmUqRFkavJU6SXxn9U7U2kvwbo-miJC8mg0nxDbmo6fI6VVGOktM3biI2doxMFhaHu1TDJtU91CyNC-Ef4AKKEqJD3cwQVe6FFql4gstjwDK_enC8o0j7TekVbgZHgz6S9C1QzBw',
    category: 'seafood',
    inStock: true,
    sourcingDetails: [
      'Sourced daily from the coastal waters of Mangalore.',
      'High in Omega-3 fatty acids and clean lean proteins. Zero chemical preservatives.',
      'Passed rigorous 14-point freshness and hygiene check this morning.'
    ],
    fishermanStory: FishermanStory(
      title: "Fisherman's Morning Net Lift",
      description:
          'Caught today at 4:30 AM by local artisanal fishermen using traditional, sustainable gill nets. Brought directly to our processing dock within 3 hours under chilled conditions.',
      tags: ['Sustainable', 'Traceable', 'Locally Sourced'],
      bgImage:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuAWVeaSqq-kxiyJCEqrEVsOVPLNqbN052VaauKN6vHMJilHjaK2T0wbpGo34Yq3G5D9XI0Oh41CXJ9M380pv8gsWygEOlV4XwYgBVUHxixWpzX5K2IJIzvCMXcZpwDurU2KdREZnfANtYyKPU4Lsn8v_Jf2kxMZRFK1-Gl5D70E8qPWdJq0-Wa84KBxL7zlJnF6I0nHux0SGEVDnR6n99CKcVLInP44aia4kGt5dQfv0rZuvDSbLB1avPe03kVgcOH56cqCBt8m5Q',
    ),
  ),
  Product(
    id: 'p2',
    name: 'Tiger Prawns (Jumbo)',
    subName: 'Deveined & Cleansed',
    price: 450.0,
    weight: '250g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuARmIPvsTTI-fH6b9_ExTIAGZbv3hPzyQ9vs1S7_Ladc_YM-CKQQOuhOEvUFQ39s2r_zhqBGXwLd1nSaVBopqdyWP05M1hP4fykFOHkEgz86ySuJUdXLBfkCKvu94WTOEQ1m1KBd0S0U8y8Od4bOlu8eDAmz2_kqconGQJd7PP_9PDqQz6wm7XGT0j-Pjx-DQ3t9B8Y45Ewpv1l59r_n9-gqC5k28VcKTMJzyv-M6ImwfKO8xZ3QoLG5Fj7ODUzgkN3hY7NgOuBNA',
    category: 'seafood',
    inStock: true,
    sourcingDetails: [
      'Freshly harvested from eco-friendly aquaculture ponds in backwaters.',
      'Sized strictly to premium grade, deshelled and meticulously deveined.',
      'Maintained at exact 2°C temperature from source to delivery.'
    ],
    fishermanStory: FishermanStory(
      title: 'Artisanal Backwater Harvest',
      description:
          'Grown naturally in low-saline estuarine waters, harvested at dawn by regional fishers utilizing selective traps. Complete transparency from farm to table.',
      tags: ['No Antibiotics', 'Estuary Harvested', 'Chilled Transit'],
      bgImage:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuAWVeaSqq-kxiyJCEqrEVsOVPLNqbN052VaauKN6vHMJilHjaK2T0wbpGo34Yq3G5D9XI0Oh41CXJ9M380pv8gsWygEOlV4XwYgBVUHxixWpzX5K2IJIzvCMXcZpwDurU2KdREZnfANtYyKPU4Lsn8v_Jf2kxMZRFK1-Gl5D70E8qPWdJq0-Wa84KBxL7zlJnF6I0nHux0SGEVDnR6n99CKcVLInP44aia4kGt5dQfv0rZuvDSbLB1avPe03kVgcOH56cqCBt8m5Q',
    ),
  ),
  Product(
    id: 'p3',
    name: 'White Pomfret (Local)',
    subName: 'Whole & Gutted',
    price: 520.0,
    weight: '500g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuCjyVhxVMaIHLAI2irNolX83ghEz2hbXMNCjz9UUzHOa4k5ObfGzaPjSY_MehFPnYm1RXMJXn15-pW-IoVAGTavFXsh6f9BgEenzLsEMv0Tnnb0mDzwtRxsNr9tO9p8YunW1s_6UWt6icZQpSjQ57vN_Lk_jhJNEzLpCo47XIDRIZN283GOOZ0V1vVIusoGi2dYscLi2yQjGCWwmPQqGiuXLjWD_uqVIiA5opOQm6woJtm-fjHU7LvZxjKdJiUZRGzOfGCIrYYeaQ',
    category: 'seafood',
    inStock: true,
    sourcingDetails: [
      'Landed at the historic Neendakara harbor within hours of fishing.',
      'Pristine silver skin, bright clear eyes, firm flesh—the absolute mark of fresh catch.',
      'Perfect for pan-frying or traditional coastal curry preparations.'
    ],
  ),
  Product(
    id: 'p4',
    name: 'Sardines (Mathi)',
    subName: 'Rich in Nutrients',
    price: 180.0,
    weight: '500g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAbJ02meNG4RYO74rpHEYq8GAMHqWv13q1Ns4Pu1hKW_XL9e6LxzG9koWQVNr_cDxAHuAD8GNn4OKD57BkgVATEIPVXDZevYQnaI3wy7irTWxZOtR4PGUdZPD0KheG_w5MrIjmyuqaynk6NFVs0wqIiUzLrbP29JtjNwfn50iqMvI108HCR8n2WOM5JTQlbiWNWKutniFUSPnmfIjycWuNbTSVu1XSnhkloBm6kvwE_sPykP2VLrFbtxn4ezqE-Ucn22rD5pspOdw',
    category: 'seafood',
    inStock: false,
    sourcingDetails: [
      'Caught locally off the Malabar coast.',
      'Extremely high in Omega-3 and calcium. 100% natural feed with no chemicals.',
      'Expected back in stock tomorrow at 7:00 AM.'
    ],
  ),
  Product(
    id: 'p5',
    name: 'Premium Mutton (Curry Cut)',
    subName: 'Tender & Grass-Fed',
    price: 850.0,
    weight: '1kg',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAP4Pd6NnRMNScbaai5eIENiX1t3U6off6WTismui0Bo2GYziA3noqPWrKn4e47vDE2qFrEZabZRWXGCTXVMikgq4nlxq1c_YW_CDmM9q8rf1xZgRYCtpVKoKMa_Eh5Toa5CENQhhJAXczYd90MfwLQieil95JXPKbw_4XaqXzRY7F_CloSKYGgsRIcgY86OsjAnwjKacWHXnCldm1tG8DScrA5ExV0zXGzPOMT1OV7PEIHPQpi8ZgFsxhJYLsK8nsRvQz4CqDruw',
    category: 'meat',
    inStock: true,
    sourcingDetails: [
      'Free-range, grass-fed goats reared ethically by regional farming cooperatives.',
      'Expertly cut bone-in pieces ideal for traditional slow-cooked curries.',
      'Vacuum packed and chilled to prevent any bacterial growth.'
    ],
  ),
  Product(
    id: 'p6',
    name: 'Fresh Mutton Chops',
    subName: 'Prime Cut',
    price: 890.0,
    weight: '1kg',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuDZ8c3zi_SlGctRsESZ3Ci3P1e2S2Z0SXMeKpN9vJ6SdYcWk9jpMX0swdF7N9ttHTEuQVE9llEie0oLKp15Wb-DKbnKZ54gPBN88fvqmxY8WJCBVfsRttuRUKhcqq1AfJRYCbJ2c-7uZRGgvQCKH2qFKZ71LnLjMHXoy4W6L0tq7c1kzDggjx4F4yltgx-QvSNzGbj4hJK-Xgu8UiuceLlI-JCN_iE9SmFyvnMLBsMCgMaHYaMRBsRihn8yZ0QnW0goO2ZfNrO3pA',
    category: 'meat',
    inStock: true,
    sourcingDetails: [
      'Gently marbled prime rib cuts providing superb flavor and tenderness.',
      'Sourced from certified organic pastoralist networks.',
      'Hygienically handled under strict 4-level inspection guidelines.'
    ],
  ),
  Product(
    id: 'p7',
    name: 'Seer Fish / Neymeen',
    subName: 'Premium Slices',
    price: 1360.0,
    weight: '1kg',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuDDnfdkzJieDM-o2dhyYTThIx7tLnJVU8aGPO20tgJ14mLJQjF7zeJI4YlWyhs_b9pVauD5RG1_QgdNYU5xnRT4kQT8TT41cLU8uChPueGAjkrprHbGZh6Epl_Mwv5Ho44lPHl3PVBxis5pOUh8g-sHciYnYe0BgJ-LbTrBitYRBw26W1zYmY-yT_nuju1r9xyY_22xOCoWdtvgYok_3fGpihctlWm40Qy-iD2uGAkLJQds_zJVHYXhw5yC9TWwXEBR8KKLqDSh0w',
    category: 'seafood',
    inStock: true,
    sourcingDetails: [
      'Massive Seer Fish steaks slice from 5kg+ sized specimens.',
      'Prized catch with rich oils, ideal for grilling or baking.',
      'Double sanitization clean with food-grade water washes.'
    ],
  ),
  Product(
    id: 'p8',
    name: 'Organic Spinach',
    subName: 'Farm Fresh Bunches',
    price: 45.0,
    weight: '1 Bunch',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuDcNXXaRLkm__bR91fne2P_RsKLrhNWVluBW2zey1iLfNtnx5zs0rf2YWBBmaxDbVQCo5vlhWz4QfZDnbzfzYQPfx8r-_qXifeuMI8ovO3vsmwBVwFUK0rTqDI21yPCp9XesfUJDKK8HiE8F7lWnjrKjRSUIAP1TPB7K9CZAD5vUTLFCGI2c_hqMIn-kcgxCvfDT0h-JvrQpUW0-ieRAnneSWWozEuQTdtlXCeRCsIvwb7Z40OKTNqUNDXfrI2djO0IbDYA777Kog',
    category: 'vegetables',
    inStock: true,
    sourcingDetails: [
      'Grown naturally in certified chemical-free soil on high-range organic farms.',
      'Harvested at twilight to ensure maximum crispness and vitamin retention.',
      'Rinsed in ozone-purified water to guarantee soil and grit removal.'
    ],
  ),
  Product(
    id: 'p9',
    name: 'Organic Tomatoes',
    subName: 'Vine-ripened Juicy',
    price: 60.0,
    weight: '500g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuAOL2RhhaEwp5VSqZ0hzeAEIHjkwvTS6uo0LhRSgR3dDkqrpNJlGBYlqM8NOyQ0sMDnKsxe1KD1kL2If-kLsLWwufolN8f2cJsFpjNmyuQifixmwgsJutnuJr4LlCFN6OBNnarc1224_xWiBv6nDETxFX3dJttKO82nYqqj275gC4EPV-W1kJouhWPEnlRM6o4gwVHdRv_jYujt3ABblqNBDcCLyYBkgYQ4HeihUU0hgfzI2VnrRxq1i1RkAsbuyo3DCsMUq1KeyA',
    category: 'vegetables',
    inStock: true,
    sourcingDetails: [
      'Naturally vine-ripened on family farm estates, rich red color.',
      'Grown without synthetic pesticides or inorganic fertilizers.',
      'Packed with lycopene, high moisture content, superb taste profile.'
    ],
  ),
  Product(
    id: 'p10',
    name: 'Fresh Salmon Fillet',
    subName: 'Atlantic Slices',
    price: 890.0,
    weight: '250g',
    image:
        'https://lh3.googleusercontent.com/aida-public/AB6AXuBGDeO1OgxS5OEOxJok_e40FszCqJdaRwyp71FmCvHvI-yx0B8OhZCf8PGrxRUWVvfgONseZjF6mKBn3MxqyI5s2RMkWVFmIo_BzgEwlzPu9UzFsgfxQlXG-4eh0hvUbmS0wWqthMQ0TyDt0poPrL6z00LfyLLl_Ipl7hi4Z1JfbwLMVnTd6mUpV0mAfAdcDHVxgoUcDyqJo-Etbf_llbl0v9onh05JoLGxx5By9RlyllvYsnEcG8GWAvdn-t9KUhet_QcMnf13Fg',
    category: 'seafood',
    inStock: true,
    sourcingDetails: [
      'Imported premium quality deep sea Atlantic Salmon.',
      'Brilliant orange marbling, high fat content, skinless boneless.',
      'Meticulously sliced by master fishmongers.'
    ],
  ),
];

const List<OnboardingSlide> onboardingSlides = [
  OnboardingSlide(
    icon: 'SearchCode',
    title: 'Browse fresh categories in your area',
    description:
        'Connecting you directly to verified local fish, meat, and fresh organic green markets.',
    image: 'assets/images/onboarding_1.png',
  ),
  OnboardingSlide(
    icon: 'Truck',
    title: 'Order fresh goods, choose your delivery time',
    description:
        'Pick a customized timing slot that works best for you, delivered directly to your doorstep.',
    image: 'assets/images/onboarding_2.png',
  ),
  OnboardingSlide(
    icon: 'ShieldCheck',
    title: '100% Fresh & Cold-Chain Quality',
    description:
        'Guaranteed fresh fish, meat & vegetables, hygienically packed in cold-transit boxes directly for your family.',
    image: 'assets/images/onboarding_3.png',
  ),
];
