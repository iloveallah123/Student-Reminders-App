//
//  ContentView.swift
//  Student Reminders App
//
//  Created by Muhammad Hussein on 9/18/26.
//

import SwiftUI

struct Assignment: Identifiable, Codable {
    var id = UUID()
    
    var className : String
    var assignmentName : String
    var icon : String
    var dueDate : Date
    var classColor : Color.Resolved
    var isCompleted : Bool = false
}

extension Assignment {
    enum CodingKeys: String, CodingKey{
        case id, className, assignmentName, icon, dueDate, classColor
        case isCompleted
    }
    
    init(from decoder: Decoder) throws{
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(UUID.self, forKey: .id)
        className = try container.decode(String.self, forKey: .className)
        assignmentName = try container.decode(String.self, forKey: .assignmentName)
        icon = try container.decode(String.self, forKey: .icon)
        dueDate = try container.decode(Date.self, forKey: .dueDate)
        classColor = try container.decode(Color.Resolved.self, forKey: .classColor)
        
        isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
    }
}

struct ContentView: View {
    
    @Environment(\.self) private var environment
    
    @State private var showPopup = false
    @State private var showBulkPopup = false
    @State private var newAssignmentName = ""
    @State private var newClassName = ""
    @State private var newDueDate = Date()
    @State private var newClassColor = Color.black
    @State private var assignments: [Assignment] = []
    @State private var editingAssignmentsID: UUID? = nil
    
    var upComingAssignments: [Assignment] {
        assignments.filter {assignment in
            assignment.isCompleted == false}.sorted{first, second in first.dueDate < second.dueDate}
    }
    
    var completedAssignments: [Assignment]{
        assignments.filter {assignment in
            assignment.isCompleted == true
        }
    }
    
    
    func deleteAssignments(for assignmentID: UUID){
        withAnimation{
            assignments.removeAll {assignment in assignment.id == assignmentID}
        }
        
        saveAssignments()
    }
    
    func toggleCompletion(for assignmentID: UUID){
        guard let index = assignments.firstIndex(where: { $0.id == assignmentID
        }) else {
            return
        }
        
        withAnimation(.easeIn(duration: 0.2)){
            assignments[index].isCompleted.toggle()
        }
        saveAssignments()
    }
    
    func saveAssignments() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            
            let data = try encoder.encode(assignments)
            
            let json = String(decoding: data, as: UTF8.self)
            print(json)
            
            
            //creates file
            let fileURL = URL.documentsDirectory
                .appending(path: "assignments.json")
            
            //adds data to the file
            try data.write(to: fileURL, options: .atomic)
            print("Saved \(assignments.count) assignments to \(fileURL.path)")
        } catch {
            print("Could not save assignments: \(error)")
        }
    }
    
    func loadAssignments(){
        //creates file
        let fileURL = URL.documentsDirectory
            .appending(path: "assignments.json")
        
        
        //checks if it exists
        guard FileManager.default.fileExists(atPath: fileURL.path) else{
            return
        }
        
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            
            let savedAssignments = try decoder.decode(
                [Assignment].self,
                from: data
            )
            
            assignments = savedAssignments
        } catch {
            print("Could not load assignments: \(error)")
        }
    }
    
    func openAssignmentForm(_ assignment: Assignment? = nil){
        editingAssignmentsID = assignment?.id
        newAssignmentName = assignment?.assignmentName ?? ""
        newClassName = assignment?.className ?? ""
        newDueDate = assignment?.dueDate ?? Date()
        
        if let assignment {
                newClassColor = Color(assignment.classColor)
            } else {
                newClassColor = .black
            }
            showPopup = true
    }
    
    var body: some View {
        NavigationStack{
            ZStack(alignment: .topLeading){
                Color(.systemBackground)
                    .ignoresSafeArea()
                
                VStack (alignment: .leading){
                    //header
                    Text("Upcoming")
                        .font(.system(size: 50))
                        .padding(.bottom, 10)
                        .padding(.leading)
                        .bold()
                    if (upComingAssignments.count == 1){
                        Text("\(upComingAssignments.count) Assignment")
                            .font(.title3)
                            .foregroundStyle(.gray)
                            .padding(.bottom, 20)
                            .padding(.leading)
                    }else {
                        Text("\(upComingAssignments.count) Assignments")
                            .font(.title3)
                            .foregroundStyle(.gray)
                            .padding(.bottom, 20)
                            .padding(.leading)
                    }
                    
                    
                    ForEach(upComingAssignments) { assignment in
                        AssignmentCard(className: assignment.className,
                                       assignmentName: assignment.assignmentName,
                                       icon: assignment.icon,
                                       dueDate: assignment.dueDate.formatted(
                                        date: .abbreviated,
                                        time: .omitted
                                       ),
                                       dueTime: assignment.dueDate.formatted(
                                        date: .omitted,
                                        time: .shortened
                                       ),
                                       classColor: Color(assignment.classColor),
                                       isCompleted: assignment.isCompleted,
                                       onToggleCompletion: {
                            toggleCompletion(for: assignment.id)
                        })
                        .transition(.opacity)
                        .contextMenu {
                            Button("Edit Assignment") {
                                openAssignmentForm(assignment)
                            }
                            Button(role: .destructive) {
                                deleteAssignments(for: assignment.id)
                            } label: {
                                Label("Delete Assignment", systemImage: "trash")
                            }
                        }
                    }
                    
                    DisclosureGroup("Completed (\(completedAssignments.count))") {
                        VStack(spacing: 12) {
                            ForEach(completedAssignments) { assignment in
                                AssignmentCard(
                                    className: assignment.className,
                                    assignmentName: assignment.assignmentName,
                                    icon: assignment.icon,
                                    dueDate: assignment.dueDate.formatted(
                                        date: .abbreviated,
                                        time: .omitted
                                    ),
                                    dueTime: assignment.dueDate.formatted(
                                        date: .omitted,
                                        time: .shortened
                                    ),
                                    classColor: Color(assignment.classColor),
                                    isCompleted: assignment.isCompleted,
                                    onToggleCompletion: {
                                        toggleCompletion(for: assignment.id)
                                    }
                                )
                                .contextMenu {
                                    Button(role: .destructive) {
                                        deleteAssignments(for: assignment.id)
                                    } label: {
                                        Label("Delete Assignment", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                    .padding(.horizontal)
                    
                    if (upComingAssignments.count == 0){
                        Text("*You're all caught up!*")
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                            .font(.title)
                            .foregroundStyle(.gray)
                        
                    }
                    
                    Spacer()
                    
                    //button to add assignments
                    HStack(){
                        
                        Spacer()
                        
                        Button(){
                            openAssignmentForm()
                        } label: {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 40))
                        }
                        .font(.title)
                        .bold()
                        .controlSize(.extraLarge)
                        .padding(.leading)
                        .padding(.trailing)
                    }
                    
                    //popup window for adding assignments
                    .sheet(isPresented: $showPopup){
                            ZStack{
                                VStack(spacing: 20){
                                    Text(editingAssignmentsID == nil ? "Add Assignment" : "Edit Assignment")
                                        .font(.title)
                                    
                                    TextField("Assignment Name", text: $newAssignmentName)
                                        .textFieldStyle(.roundedBorder)
                                        .padding(.leading)
                                        .padding(.trailing)
                                    
                                    TextField("Class Name", text: $newClassName)
                                        .textFieldStyle(.roundedBorder)
                                        .padding(.leading)
                                        .padding(.trailing)
                                    
                                    
                                    
                                    Button(){
                                        showBulkPopup = true
                                    } label: {
                                        Image(systemName: "folder.badge.plus")
                                            .font(.system(size: 20))
                                            .padding(5)
                                        Text("Bulk Add Assignments")
                                            .font(.system(size: 16))
                                            .padding(5)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.primary)
                                    
                                    
                                    
                                    DatePicker(
                                        "Due Date",
                                        selection: $newDueDate,
                                        displayedComponents: [.date, .hourAndMinute]
                                    )
                                    .padding(.leading)
                                    .padding(.trailing)
                                    
                                    ColorPicker("Assignment Color", selection: $newClassColor)
                                        .padding(.leading)
                                        .padding(.trailing)
                                    
                                    Button(action: {
                                        if let id = editingAssignmentsID {
                                            guard let index = assignments.firstIndex(where: { $0.id == id }) else {
                                                return
                                            }
                                            
                                            assignments[index].assignmentName = newAssignmentName
                                            assignments[index].className = newClassName
                                            assignments[index].dueDate = newDueDate
                                            assignments[index].classColor = newClassColor.resolve(in: environment)
                                            
                                            saveAssignments()
                                            showPopup = false
                                            return
                                        }
                                        
                                        let assignment = Assignment(className: newClassName, assignmentName: newAssignmentName, icon: "book", dueDate: newDueDate, classColor: newClassColor.resolve(in: environment))
                                        
                                        assignments.append(assignment)
                                        saveAssignments()
                                        newAssignmentName = ""
                                        showPopup = false
                                        
                                    }) {
                                        HStack(spacing: 8) {
                                            Image(systemName: "square.and.arrow.down")
                                            Text("Save")
                                                .fontWeight(.semibold)
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.large)
                                    .disabled(newAssignmentName.isEmpty)
                                }
                                
                                // button to close popup
                                Button(){
                                    showPopup = false
                                } label: {
                                    Image(systemName: "xmark.circle")
                                        .font(.system(size: 40))
                                }
                                .controlSize(.extraLarge)
                                .bold()
                                .padding()
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            }
                            .fullScreenCover(isPresented: $showBulkPopup) {
                                BulkAdd(showBulkPopup: $showBulkPopup) { payload in
                                    
                                    let service = OpenRouterService()
                                    
                                    return try await service.sendRequest(
                                        text: payload.text
                                    )
                                }
                            }
                    }
                }
            }
            .onAppear{
                loadAssignments()
            }
        }
    }
}




struct AssignmentCard: View{
    
    let className: String
    let assignmentName: String
    let icon: String
    let dueDate: String
    let dueTime: String
    let classColor: Color
    let isCompleted: Bool
    let onToggleCompletion: () -> Void
    @State private var isCompleting = false
    
    
    var body: some View{
        HStack{
            
            //completion button
            Button {
                if isCompleted {
                    onToggleCompletion()
                } else {
                    isCompleting = true

                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        onToggleCompletion()
                    }
                }
            } label: {
                Image(
                    systemName: (isCompleted || isCompleting)
                        ? "checkmark.circle.fill"
                        : "circle"
                )
                .font(.system(size: 30))
                .foregroundStyle(classColor)
            }
            .buttonStyle(.plain)
            .disabled(isCompleting)
            .padding(.trailing, 10)
            
            
            VStack (alignment: .leading){
                Text(assignmentName)
                    .font(.title2)
                    .foregroundStyle(.black)
                    .bold()
                if !isCompleted{
                    Text(className)
                        .bold()
                        .foregroundStyle(classColor)
                    Text("Due " + dueDate + ", " + dueTime)
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
            }
            Spacer()
            
            if !isCompleted{
                Image(systemName: icon)
                    .font(.system(size: 40))
                    .frame(width:56, alignment: .center)
                    .padding()
                    .foregroundStyle(classColor)
            }
            
        }
        .padding()
        .background(
            (RoundedRectangle(cornerRadius: 14, style: .continuous))
                .fill(Color(.white))
                    .shadow(radius: 4)
        )
        .padding(.leading)
        .padding(.trailing)
    }
}

#Preview {
    ContentView()
}
