select volume, idbra,numpag,numorig,idvolume,tipodocu,ArchivioProvenienza,* from
spartiti where
ArchivioProvenienza Like 'real%'
order by volume, tipodocu desc, numpag