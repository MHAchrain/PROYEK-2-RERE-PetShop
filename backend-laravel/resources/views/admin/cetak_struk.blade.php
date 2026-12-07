<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Cetak Struk - ReRe Petshop</title>
    <style>
        @page {
            size: 58mm auto;
            margin: 1mm;
        }
        body {
            font-family: 'Courier New', Courier, monospace;
            font-size: 10px;
            line-height: 1.4;
            color: #000;
            margin: 0;
            padding: 4px;
        }
        pre {
            font-family: 'Courier New', Courier, monospace;
            font-size: 9px;
            line-height: 1.4;
            margin: 0;
            white-space: pre-wrap;
            word-break: break-word;
        }
        .no-print {
            margin-top: 12px;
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
        }
    </style>
</head>
<body onload="window.print()">
    <div style="text-align:center; width:44mm;">
        <div style="font-size:12px; font-weight:bold;">&#10;RERE PETSHOP</div>
        <div style="font-size:8px; font-weight:bold;">{{ strtoupper($subtitle ?? 'STRUK TRANSAKSI') }}</div>
    </div>
<pre>
================================
@foreach($meta as $label => $val)
{{ str_pad($label, 11) }}: {{ $val }}
@endforeach
@if(!empty($items))
--------------------------------
@foreach($items as $item)
{{ $item['name'] }}
{{ $item['qty'] }} x Rp {{ number_format($item['price'], 0, ',', '.') }} = Rp {{ number_format($item['subtotal'], 0, ',', '.') }}
@endforeach
@endif
@if(!empty($totals))
--------------------------------
@foreach($totals as $label => $val)
{{ str_pad($label, 11) }}: {{ $val }}
@endforeach
@endif
================================
  Terima kasih telah berbelanja


</pre>

    <div class="no-print">
        <button class="btn-print" onclick="window.print()">Cetak Ulang</button>
    </div>
</body>
</html>
