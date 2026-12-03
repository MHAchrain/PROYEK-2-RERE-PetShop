<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Cetak Struk - ReRe Petshop</title>
    <style>
        @page {
            size: 58mm auto;
            margin: 2mm;
        }
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
        }
        body {
            font-family: 'Courier New', Courier, monospace;
            font-size: 11px;
            line-height: 1.35;
            color: #000;
            width: 54mm;
            margin: 0 auto;
            padding: 4px;
        }
        .center { text-align: center; }
        .right { text-align: right; }
        .bold { font-weight: bold; }
        .title { font-size: 14px; font-weight: bold; }
        .sub { font-size: 10px; }
        .line {
            border-top: 1px dashed #000;
            margin: 6px 0;
        }
        table {
            width: 100%;
            border-collapse: collapse;
        }
        td {
            vertical-align: top;
            padding: 1.5px 0;
        }
        .no-print {
            margin-top: 12px;
            text-align: center;
        }
        .btn-print {
            padding: 6px 14px;
            font-size: 12px;
            cursor: pointer;
            background: #981b1e;
            color: #fff;
            border: none;
            border-radius: 6px;
        }
        @media print {
            .no-print { display: none; }
            body { width: 100%; padding: 0; }
        }
    </style>
</head>
<body onload="window.print()">
    <div class="center">
        <div class="title">RERE PETSHOP</div>
        <div class="sub">Tangerang · Petshop &amp; Grooming</div>
        <div class="sub">{{ $subtitle ?? 'STRUK TRANSAKSI' }}</div>
    </div>

    <div class="line"></div>

    <table>
        @foreach($meta as $label => $val)
            <tr>
                <td>{{ $label }}</td>
                <td class="right bold">{{ $val }}</td>
            </tr>
        @endforeach
    </table>

    @if(!empty($items))
        <div class="line"></div>
        <table>
            @foreach($items as $item)
                <tr>
                    <td colspan="2" class="bold">{{ $item['name'] }}</td>
                </tr>
                <tr>
                    <td>{{ $item['qty'] }} x Rp {{ number_format($item['price'], 0, ',', '.') }}</td>
                    <td class="right">Rp {{ number_format($item['subtotal'], 0, ',', '.') }}</td>
                </tr>
            @endforeach
        </table>
    @endif

    @if(!empty($totals))
        <div class="line"></div>
        <table>
            @foreach($totals as $label => $val)
                <tr>
                    <td class="{{ $loop->last ? 'bold' : '' }}">{{ $label }}</td>
                    <td class="right bold">{{ $val }}</td>
                </tr>
            @endforeach
        </table>
    @endif

    <div class="line"></div>
    <div class="center sub">
        Terima kasih telah berbelanja<br>
        di ReRe Petshop!
    </div>

    <div class="no-print">
        <button class="btn-print" onclick="window.print()">Cetak Ulang</button>
    </div>
</body>
</html>
