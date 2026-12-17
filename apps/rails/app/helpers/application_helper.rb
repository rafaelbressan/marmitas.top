module ApplicationHelper
  # "R$ 18", nao "R$ 18,00" (docs/SITE.md §5, regra 1).
  def preco_br(valor)
    valor = valor.to_f
    return "R$ #{valor.to_i}" if valor == valor.to_i

    "R$ #{format('%.2f', valor).tr('.', ',')}"
  end

  # "chegou as 10h32", nunca "10:32:00" (docs/SITE.md §5, regra 2).
  def hora_br(tempo)
    tempo.strftime("%Hh%M")
  end

  # Primeiro nome + inicial do sobrenome: numa pagina indexada o nome completo
  # de quem avaliou fica preso ao Google para sempre (docs/SITE.md §3.4).
  def nome_publico_avaliador(user)
    partes = user.name.to_s.split(" ")
    return user.name if partes.size < 2

    "#{partes.first} #{partes.last.first}."
  end
end
