module ApplicationHelper
  def navigation
    @navigation ||= {
      root_path => [ "Dashboard", :grid ],
      profile_path => [ "Meu perfil", :user, "Organize seus objetivos, competências e níveis de senioridade de interesse." ],
      opportunities_path => [ "Oportunidades", :case, "Encontre vagas e programas de formação no ecossistema Salesforce." ],
      applications_path => [ "Candidaturas", :send, "Acompanhe o andamento e o histórico de cada candidatura." ],
      learning_path => [ "Capacitações", :cap, "Explore cursos gratuitos, bootcamps, projetos práticos, eventos, trilhas de aprendizagem, certificações e vouchers." ],
      compatibility_path => [ "Compatibilidade", :target, "Compare as evidências do seu currículo com os requisitos de cada oportunidade." ],
      automations_path => [ "Automatizações", :bolt, "Organize rotinas de atualização autorizadas e acompanhe suas execuções." ],
      settings_path => [ "Configurações", :settings, "Gerencie preferências de uso, privacidade e armazenamento local." ]
    }
  end

  def current_page_info
    return navigation.fetch(opportunities_path) if controller.is_a?(OpportunitiesController) && request.path != learning_path
    return navigation.fetch(profile_path) if controller.is_a?(ProfileAreaController)
    navigation.fetch(request.path.chomp("/").presence || root_path)
  end

  ICONS = {
    grid: "M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z",
    user: "M16 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0 M4 21v-2a5 5 0 0 1 5-5h6a5 5 0 0 1 5 5v2",
    case: "M9 6V4q0-1 1-1h4q1 0 1 1v2 M5 6h14q3 0 3 3v9q0 3-3 3H5q-3 0-3-3V9q0-3 3-3 M2 11q10 5 20 0 M12 12v3",
    send: "M22 2 2 10l8 4 4 8z M10 14 22 2",
    cap: "M1 9l11-6 11 6-11 6z M5 12v5q7 6 14 0v-5 M22 10v7",
    target: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0 M12 12h.1",
    bolt: "M14 2 4 14h7l-1 8 10-12h-7z",
    settings: "M10 2h4l.6 2.5 2 .9 2.3-1.2 2.7 3.5-1.8 2 .3 2.3 2 1.5-1.6 4-2.7-.2-1.7 1.5-.2 2.5-4.1.7-1.2-2.3-2.2-.7-2.2 1.1-3-3 1.1-2.3-.6-2.2L2 11l1-4 2.6-.1 1.8-1.5L8 3z M15.5 12a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0",
    panel: "M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2 M9 4v16",
    sun: "M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0 M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5",
    moon: "M21 14A9 9 0 0 1 10 3a9.2 9.2 0 1 0 11 11Z",
    menu: "M3 5h18M3 12h18M3 19h18",
    close: "M5 5l14 14M5 19 19 5",
    arrow: "M3 12h17m-6-6 6 6-6 6",
    activity: "M2 12h5l3-9 4 18 3-9h5",
    clock: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M12 7v5l3 2",
    search: "M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0 M15 15l6 6",
    book: "M12 6Q7 3 2 5v14q5-2 10 1 5-3 10-1V5q-5-2-10 1v14"
  }.freeze

  def icon(name)
    tag.svg(viewBox: "0 0 24 24", width: 20, height: 20, fill: "none", stroke: "currentColor",
      "stroke-width": 1.75, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": true) do
      tag.path(d: ICONS.fetch(name))
    end
  end
end
