SELECT count(*),percresto,idvolume,archivioprovenienza--,idbra
--select idbra,idvolume,*
  FROM spartiti
  WHERE --tipodocu = 'V'/* and (idbra = idvolume */ /* or id_univoco_globale=idvolume) */AND
     archivioprovenienza LIKE @Prove  -- AND (a.tipoMulti LIKE 'PDF%' OR a.tipoMulti LIKE 'PD%' OR a.tipoMulti IS NULL) ORDER BY a.titolo, a.strumento */;
--percresto = "\JamsetPDF\PDF REAL BOOK\BookBb\Varie\TrascrizioniSoli\trompette 476 transcription jazz solos pdf\"
--and idvolume is null
--and not TipoDocu='V'--and idvolume=idbra
group by PercResto,idvolume,archivioprovenienza--,idbra