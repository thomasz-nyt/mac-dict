// Made-up entries that mirror the tag structure of Apple's dictionaries.
// Never paste real dictionary content here: it is copyrighted.
enum MarkupSamples {
    static func document(_ body: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:d="http://www.apple.com/DTDs/DictionaryService-1.0.rng"><head/><body>\(body)</body></html>
        """
    }

    static let english = document("""
    <d:entry id="e1" d:title="blick" class="entry">
    <span class="hg x_xh0"><span class="hw">bli<span class="hsb"/>ck </span><span dialect="AmE" class="prx"> | <span dialect="AmE" class="ph t_respell">blik<d:prn/></span> | </span></span>
    <span class="sg">
      <span class="se1 x_xd0">
        <span class="posg x_xdh"><span class="pos"><span class="gp tg_pos">noun </span></span></span>
        <span class="msDict x_xd1 t_core"><span class="df">a small made-up object</span><span class="gp tg_df">: </span><span class="eg"><span class="ex"> the blick sat there</span><span class="gp tg_eg"> | </span></span><span class="eg"><span class="ex"><span class="bold">two</span> <span class="bold">blicks</span></span></span></span>
        <span class="msDict x_xd1 hasSn t_subsense"><span class="gp sn">• </span><span class="gg"><span class="gp">[</span>as modifier<span class="gp">] </span></span><span class="df">resembling such an object</span></span>
      </span>
      <span class="se1 x_xd0">
        <span class="x_xdh"><span class="posg"><span class="pos"><span class="gp tg_pos">verb </span></span><span class="infg">(<span class="inf">blick </span><span dialect="AmE" class="prx"> | <span dialect="AmE" class="ph">blek<d:prn/></span> |</span>)</span></span><span dialect="AmE" class="prx"> | <span dialect="AmE" class="ph">bleek<d:prn/></span> | </span></span>
        <span class="se2 x_xd1 hasSn"><span class="gp sn">1 </span><span class="msDict x_xd1sub t_first"><span class="df">to move in a made-up way</span></span></span>
      </span>
    </span>
    <span class="subEntryBlock x_xo0 t_phrasalVerbs"><span class="gp">PHRASAL VERBS </span><span class="subEntry x_xo1"><span class="x_xoh"><span class="l">blick up </span></span><span class="msDict x_xo2 t_core"><span class="df">to tidy in a made-up way</span></span></span></span>
    <span class="subEntryBlock x_xo0 t_derivatives"><span class="gp">DERIVATIVES </span><span class="subEntry x_xo1"><span class="x_xoh"><span class="l">blickness </span><span class="posg"><span class="pos">noun</span></span></span></span></span>
    <span class="etym x_xo0"><span class="gp tg_etym">ORIGIN </span><span class="x_xo1">invented for this test.</span></span>
    </d:entry>
    """)

    static let inflectionOnly = document("""
    <d:entry id="e3" d:title="blick" class="entry">
    <span class="sg"><span class="se1"><span class="x_xdh"><span class="posg"><span class="pos">verb </span><span class="infg">(<span class="prx"><span class="ph">blek</span></span>)</span></span></span><span class="msDict"><span class="df">to move</span></span></span></span>
    </d:entry>
    """)

    static let pinyinMatch = document("""
    <d:entry id="e4" d:title="闰" class="entry">
    <span class="gramb"><span class="semb"><span class="trg"><span class="trans">leap</span></span></span></span>
    </d:entry>
    """)

    static let empty = document("""
    <d:entry id="e5" d:title="blicked" class="entry"><span class="hwg"><span class="hw">blicked</span></span></d:entry>
    """)

    static let bilingual = document("""
    <d:entry id="e2" d:title="blick" class="entry">
    <span class="hwg x_xh0"><span class="hw">blick </span><span dialect="BrE" class="prx"><span class="gp"> | BrE </span><span dialect="BrE" class="ph">blɪk</span></span><span dialect="AmE" class="prx"><span class="gp">AmE </span><span dialect="AmE" class="ph">blɛk<span class="gp tg_ph">, </span></span></span></span>
    <span class="gramb x_xd0 hasSn"><span class="x_xdh"><span class="gp sn">A. </span><span class="ps">noun </span></span>
      <span class="semb x_xd1 hasSn"><span class="gp x_xdh sn">① </span><span class="trg x_xd2"><span class="ind">(object) </span><span class="trans">小物件 </span><span class="trans ty_pinyin">xiǎo wùjiàn</span></span>
        <span class="exg x_xd2"><span class="x_xdh"><span class="sn">▸ </span><span class="ex">a red blick </span></span><span class="trg x_xd3"><span class="trans">红色小物件</span></span></span>
      </span>
    </span>
    <span class="pvb x_xo0"><span class="pvsec x_xo1"><span class="pvg x_xoh"><span class="pv">blick up </span></span><span class="gramb x_xo2"><span class="semb x_xo3"><span class="trg"><span class="trans">整理</span></span></span></span></span></span>
    </d:entry>
    """)
}
