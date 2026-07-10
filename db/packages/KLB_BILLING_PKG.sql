--------------------------------------------------------------------------------
-- Package : KLB_BILLING_PKG
-- Theme   : Client Zone - Invoices & payments (Colibri Desktop)
-- Role    : Reached via the SECURED dispatcher (authorisation enforced there:
--           [COLIBRI][FINANCE]). Reads are direct; the PDF is a contract (501).
--             CZ_INVOICE_LIST / CZ_INVOICE_GET / CZ_INVOICE_PDF
--------------------------------------------------------------------------------
create or replace package klb_billing_pkg as
  procedure list_invoices  (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_invoice    (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_invoice_pdf(p_params clob, p_status out varchar2, p_message out varchar2);
  -- Records a payment on an unpaid invoice: sets status=PAID + paid_date,
  -- pay_method (CARD/SEPA/MOMO/WIRE) and pay_ref (masked reference). Via TAPI.
  procedure pay_invoice    (p_params clob, p_status out varchar2, p_message out varchar2);
end klb_billing_pkg;
/
create or replace package body klb_billing_pkg as

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object; apex_json.write('status', p_status);
    apex_json.write('message', p_message); apex_json.close_object;
  end write_status;

  procedure list_invoices(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('invoices');
    for r in (select invoice_id, invoice_number, amount, currency, status,
                     to_char(issue_date,'YYYY-MM-DD') issue_dt,
                     to_char(due_date,'YYYY-MM-DD') due_dt, period_label
                from klb_invoice_t where instance_id = l_instance
               order by issue_date desc) loop
      apex_json.open_object;
      apex_json.write('invoice_id', r.invoice_id);
      apex_json.write('invoice_number', r.invoice_number);
      apex_json.write('amount', r.amount);
      apex_json.write('currency', r.currency);
      apex_json.write('status', r.status);
      apex_json.write('issue_date', r.issue_dt);
      apex_json.write('due_date', r.due_dt);
      apex_json.write('period', r.period_label);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Invoice list error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_invoices;

  procedure get_invoice(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_id       number;
  begin
    apex_json.parse(p_params);
    l_id := apex_json.get_number('invoice_id');
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    for r in (select invoice_number, amount, currency, status,
                     to_char(issue_date,'YYYY-MM-DD') issue_dt,
                     to_char(due_date,'YYYY-MM-DD') due_dt, period_label,
                     to_char(paid_date,'YYYY-MM-DD') paid_dt, pay_method, pay_ref
                from klb_invoice_t where instance_id = l_instance and invoice_id = l_id) loop
      apex_json.write('invoice_number', r.invoice_number);
      apex_json.write('amount', r.amount);
      apex_json.write('currency', r.currency);
      apex_json.write('status', r.status);
      apex_json.write('issue_date', r.issue_dt);
      apex_json.write('due_date', r.due_dt);
      apex_json.write('period', r.period_label);
      apex_json.write('paid_date', r.paid_dt);
      apex_json.write('pay_method', r.pay_method);
      apex_json.write('pay_ref', r.pay_ref);
    end loop;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Invoice get error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_invoice;

  --------------------------------------------------------------------------
  procedure pay_invoice(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_id       number;
    l_method   varchar2(32);
    l_ref      varchar2(256);
    l_row      klb_invoice_t%rowtype;
    l_st       klb_invoice_t.status%type;
  begin
    apex_json.parse(p_params);
    l_id     := apex_json.get_number('invoice_id');
    l_method := upper(nvl(apex_json.get_varchar2('method'), 'CARD'));
    l_ref    := apex_json.get_varchar2('reference');
    if l_id is null then
      p_status := '400'; p_message := 'invoice_id is required.';
      write_status(p_status, p_message); return;
    end if;
    begin
      select status into l_st from klb_invoice_t
       where instance_id = l_instance and invoice_id = l_id;
    exception
      when no_data_found then
        p_status := '404'; p_message := 'Invoice not found.';
        write_status(p_status, p_message); return;
    end;
    if l_st = 'PAID' then
      p_status := '400'; p_message := 'This invoice is already paid.';
      write_status(p_status, p_message); return;
    end if;

    l_row := klb_invoice_tapi.read_row(p_invoice_id => l_id);
    l_row.status     := 'PAID';
    l_row.paid_date  := sysdate;
    l_row.pay_method := l_method;
    l_row.pay_ref    := l_ref;
    klb_invoice_tapi.update_row(p_row => l_row);
    commit;

    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('invoice_id', l_id);
    apex_json.write('paid_date', to_char(sysdate, 'YYYY-MM-DD'));
    apex_json.write('message', 'Payment recorded.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Payment error: ' || sqlerrm;
      write_status(p_status, p_message);
  end pay_invoice;

  -- Returns a downloadable invoice document (plain-text, base64-encoded).
  -- The frontend turns content_b64 into a file download. (A true PDF would be
  -- rendered by a document service later; this keeps the flow functional.)
  procedure get_invoice_pdf(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_id       number;
    l_txt      varchar2(4000);
    l_b64      varchar2(8000);
    l_found    boolean := false;
  begin
    apex_json.parse(p_params);
    l_id := apex_json.get_number('invoice_id');
    for r in (
      select i.invoice_number, i.amount, i.currency, i.status, i.period_label,
             to_char(i.issue_date,'YYYY-MM-DD') issue_dt, to_char(i.due_date,'YYYY-MM-DD') due_dt,
             n.company_name
        from klb_invoice_t i join klb_instance_t n on n.instance_id = i.instance_id
       where i.instance_id = l_instance and i.invoice_id = l_id
    ) loop
      l_found := true;
      l_txt := 'POPAY COLIBRI - FACTURE / INVOICE' || chr(10)
            || '=================================' || chr(10)
            || 'Societe   : ' || r.company_name || chr(10)
            || 'Facture   : ' || r.invoice_number || chr(10)
            || 'Periode   : ' || r.period_label || chr(10)
            || 'Emission  : ' || r.issue_dt || chr(10)
            || 'Echeance  : ' || r.due_dt || chr(10)
            || 'Statut    : ' || r.status || chr(10)
            || 'Montant   : ' || to_char(r.amount) || ' ' || r.currency || chr(10)
            || '=================================' || chr(10)
            || 'Popay - Boost HR';
    end loop;
    if not l_found then
      p_status := '404'; write_status('404', 'Invoice not found.'); return;
    end if;
    l_b64 := utl_raw.cast_to_varchar2(utl_encode.base64_encode(utl_raw.cast_to_raw(l_txt)));
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('filename', 'invoice.txt');
    apex_json.write('mime', 'text/plain');
    apex_json.write('content_b64', l_b64);
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Invoice PDF error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_invoice_pdf;

end klb_billing_pkg;
/
